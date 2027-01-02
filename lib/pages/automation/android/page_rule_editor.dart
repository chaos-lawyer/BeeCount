part of 'page_rules_page.dart';

/// Temporary candidates are kept separate from the rule. Only structural
/// selectors, the expected payment method and a trial digest are persisted.
class _RuleEditor extends StatefulWidget {
  const _RuleEditor(
      {required this.initial,
      required this.copy,
      required this.pickedAt,
      required this.settings,
      required this.options,
      required this.operation});
  final RuleMap? initial;
  final bool copy;
  final int? pickedAt;
  final RuleMap settings, options;
  final RuleOperation operation;
  @override
  State<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<_RuleEditor> with WidgetsBindingObserver {
  AppLocalizations get l => AppLocalizations.of(context);
  late final _name = TextEditingController(text: widget.initial?['name']);
  late final _keyword = TextEditingController(text: widget.initial?['keyword']);
  late final _noteText =
      TextEditingController(text: widget.initial?['defaultNote']);
  late final _channelText =
      TextEditingController(text: widget.initial?['channel']);
  late final RuleMap _rule = {
    'id': const Uuid().v4(),
    'owner': widget.options['owner'],
    'enabled': true,
    'mode': 'inherit',
    'verified': false,
    'sampleHash': '',
    'channel': '',
    'accountId': 0,
    'accountKey': '',
    'currency': 'CNY',
    ...?widget.initial,
    'fields': Map<String, dynamic>.from(widget.initial?['fields'] ?? {}),
  };
  RuleMap get _fields => _rule['fields'];
  RuleMap? _sample, _preview;
  List<RuleMap> get _ledgers => ruleRows(widget.options['ledgers']);
  RuleMap? get _ledger => _choice(_ledgers, _rule, 'ledger');
  RuleMap? get _category =>
      _choice(ruleRows(_ledger?['categories']), _rule, 'category');
  RuleMap? get _account =>
      _choice(ruleRows(_ledger?['accounts']), _rule, 'account');
  bool _busy = false,
      _waiting = false,
      _dirty = false,
      _sameSample = false,
      _tile = false;
  int _seconds = 10, _generation = 0;
  int? _pausedAt;
  Timer? _poll, _expiry, _debounce;
  String? _error;
  bool get _isCustom => _rule['page'] == 'custom';
  bool get _reviewOnly =>
      _rule['page'] == 'detail' || (!_isCustom && _defaultAccount);
  bool get _verified => !_reviewOnly && (_isCustom || _rule['verified'] == true);
  bool get _trial => !_reviewOnly && _rule['sampleHash']?.isNotEmpty == true;
  String get _modeValue => _ruleMode(_rule, widget.settings);
  bool get _previewValid => (_preview?['amountCents'] ?? 0) > 0;
  bool get _hasReceipt => _rule['app'] != null;
  bool get _blank =>
      widget.initial == null && !_hasReceipt && !_dirty && !_busy && !_waiting;
  bool get _picked => _sample?['pickedFields'] != null;
  bool get _showFieldsFirst =>
      _picked ||
      (_hasReceipt && !_waiting && _sample == null && _error == null);
  bool get _inferredDetail => _rule['inferredDetail'] == true;
  bool get _defaultAccount => _rule['defaultAccount'] == true;
  bool get _hasChannel => _fields['channel'] != null && _rule['channel'] != '';
  bool get _invalidChannel =>
      _fields['channel'] != null && !_validChannel(_channelText.text);
  bool get _conflict =>
      _conflicts(_serialized, ruleRows(widget.settings['rules']));
  bool get _paid => _selected('amount')?['paid'] == true;
  bool _required(String field) =>
      field == 'amount' || (_inferredDetail && field == 'time');
  Map<String, String> get _labels => {
        'amount': _paid ? l.pageProbePaid : l.importFieldAmount,
        'category': l.pageRulesReceiptCategory,
        'merchant': l.pageProbeMerchant,
        'note': l.importFieldNote,
        'channel': l.pageProbeChannel,
        'time': l.pageProbeTime,
        'order': l.pageProbeOrder,
      };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.initial == null && _ledgers.length == 1) {
      _bind('ledger', _ledgers.first);
    }
    if (widget.pickedAt != null) {
      _waiting = true;
      _readCapture(_generation, pickedAt: widget.pickedAt);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _debounce?.cancel();
    _expiry?.cancel();
    _name.dispose();
    _keyword.dispose();
    _noteText.dispose();
    _channelText.dispose();
    if (_waiting || _sample != null) unawaited(_cancelNative());
    super.dispose();
  }

  Future<void> _cancelNative() async {
    try {
      await PageRulesChannel.run('cancel');
    } catch (_) {/* bounded native lifetime */}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _poll?.cancel();
    if (state == AppLifecycleState.paused) {
      _pausedAt = _blank ? DateTime.now().millisecondsSinceEpoch : null;
    }
    if (state != AppLifecycleState.resumed) return;
    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (_waiting) {
      _readCapture(_generation);
    } else if (pausedAt != null &&
        _blank &&
        ModalRoute.isCurrentOf(context) == true) {
      _resumePick(pausedAt);
    }
  }

  Future<void> _resumePick(int pausedAt) async {
    final id = ++_generation;
    try {
      final state = await PageRulesChannel.state();
      final pickedAt = state.pickedAt;
      if (!mounted ||
          id != _generation ||
          !_blank ||
          !state.ready ||
          state.capturing ||
          state.issue.isNotEmpty ||
          pickedAt == null ||
          pickedAt < pausedAt) {
        return;
      }
      // Fetch the sample separately and verify the same pick is still current.
      await _readCapture(id, pickedAt: pickedAt);
    } catch (_) {
      // No capture was requested in this editor. Leave manual capture available.
    }
  }

  List<RuleMap> _candidates(String field) => ruleRows(_sample?['candidates'])
      .where((e) => e['field'] == field)
      .toList();

  RuleMap? _selected(String field) => _candidates(field)
      .where((e) => e['selector'] == _fields[field])
      .firstOrNull;

  void _resetVerification() {
    _rule['verified'] = false;
    _rule['sampleHash'] = '';
    _sameSample = false;
  }

  Future<void> _capture(int seconds) async {
    if (_waiting || _busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _expiry?.cancel();
    _debounce?.cancel();
    final id = ++_generation;
    setState(() {
      _sample = null;
      _preview = null;
      _error = null;
      _sameSample = false;
      _tile = seconds == 0;
      _waiting = true;
    });
    try {
      if (await PageRulesChannel.run('capture', seconds)) {
        _schedule(id);
        return;
      }
    } catch (_) {}
    if (mounted && id == _generation) {
      setState(() {
        _waiting = false;
        _error = l.pageRulesPermissionHint;
      });
    }
  }

  void _schedule(int id) {
    if (!mounted || id != _generation || !_waiting) return;
    _poll?.cancel();
    _poll = Timer(const Duration(seconds: 1), () => _readCapture(id));
  }

  bool _validPicks(RuleMap sample) {
    if (!sample.containsKey('pickedFields')) return true;
    final picks = sample['pickedFields'];
    if (picks is! RuleMap ||
        !picks.containsKey('amount') ||
        (sample['inferredDetail'] == true && !picks.containsKey('time'))) {
      return false;
    }
    final candidates = ruleRows(sample['candidates']);
    return picks.entries.every((e) =>
        _labels.containsKey(e.key) &&
        e.value is String &&
        e.value.isNotEmpty &&
        candidates
                .where((row) =>
                    row['field'] == e.key && row['selector'] == e.value)
                .length ==
            1);
  }

  void _applyPicks(RuleMap picks) {
    final changed = !mapEquals(picks, _fields);
    _fields
      ..clear()
      ..addAll(picks);
    final channel = _selected('channel')?['value'] ?? '';
    if (changed || channel != _rule['channel']) _resetVerification();
    _setChannel(channel);
    _bindReceiptCategory();
  }

  void _bindReceiptCategory() {
    final value = _selected('category')?['value'];
    // Two receipts can expose the same selector with different categories.
    if (value != _rule['receiptCategory']) _resetVerification();
    if (value == null) {
      _rule.remove('receiptCategory');
    } else {
      _rule['receiptCategory'] = value;
    }
  }

  static bool _validChannel(String text) {
    if (text.length > 72 ||
        !RegExp(r'\p{L}', unicode: true).hasMatch(text) ||
        RegExp(r'\p{Nd}', unicode: true).allMatches(text).length > 4 ||
        RegExp(r'[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]|://', unicode: true)
            .hasMatch(text)) {
      return false;
    }
    return !RegExp(
            r'密码|密碼|口令|验证码|驗證碼|校验码|校驗碼|安全码|安全碼|动态码|動態碼|password|passcode|verificationcode|securitycode|cvv|cvc|otp|pin(?:$|[^a-z])')
        .hasMatch(_channelKey(text));
  }

  void _setChannel(String channel, {bool typing = false}) {
    if (!typing) _channelText.text = channel;
    if (!_validChannel(channel)) channel = '';
    channel = channel.trim();
    if (_rule['channel'] == channel) return;
    _rule['channel'] = channel;
    if (!_defaultAccount) _bind('account', null);
  }

  String? get _sampleChannel {
    final rows = _candidates('channel')
        .where((row) => row['selector'] == _fields['channel']);
    if (rows.length != 1) return null;
    final value = rows.single['value'];
    return value is String &&
            _validChannel(value) &&
            _channelKey(value) != _channelKey(_rule['channel'])
        ? value
        : null;
  }

  Future<void> _readCapture(int id, {int? pickedAt}) async {
    try {
      final state = await PageRulesChannel.state(includeSample: true);
      if (!mounted || id != _generation) return;
      if (!_waiting &&
          (pickedAt == null ||
              !_blank ||
              ModalRoute.isCurrentOf(context) != true ||
              WidgetsBinding.instance.lifecycleState !=
                  AppLifecycleState.resumed)) {
        return;
      }
      final sample = state.sample;
      const ttl = PageRulesSnapshot.sampleLifetime;
      final now = DateTime.now().millisecondsSinceEpoch;
      final age = now - (sample?['capturedAt'] as int? ?? now);
      if (pickedAt != null &&
          (state.pickedAt != pickedAt ||
              state.capturing ||
              !state.ready ||
              state.issue.isNotEmpty ||
              age < 0 ||
              age >= ttl.inMilliseconds)) {
        // A newer sample belongs to a different user action. Leave it intact.
        setState(() {
          _waiting = false;
          _error = l.pageRulesSampleExpired;
        });
        return;
      }
      if (state.capturing) {
        _schedule(id);
        return;
      }
      final inferred = sample?['inferredDetail'] == true;
      final differentPage = sample != null &&
          _hasReceipt &&
          (_rule['app'] != sample['app'] ||
              _rule['page'] != sample['page'] ||
              _inferredDetail != inferred);
      if (sample == null ||
          !state.ready ||
          sample['sampleHash'] is! String ||
          (inferred && sample['page'] != 'detail') ||
          !_validPicks(sample) ||
          differentPage) {
        setState(() {
          _waiting = false;
          if (sample == null && state.issue.isNotEmpty) {
            _error = _issue(l, state.issue, capture: true);
          } else if (differentPage) {
            _error = l.pageRulesDifferentPage;
          } else {
            _error = l.pageRulesCaptureFailed;
          }
        });
        await _cancelNative();
        return;
      }
      final first = !_hasReceipt;
      setState(() {
        _waiting = false;
        _dirty = true;
        _sample = sample;
        if (first) {
          _rule['app'] = sample['app'];
          if (sample['appName'] is String &&
              (sample['appName'] as String).isNotEmpty) {
            _rule['appName'] = sample['appName'];
          }
          _rule['page'] = sample['page'];
          if (sample['pageAnchors'] is List) {
            _rule['pageAnchors'] = (sample['pageAnchors'] as List)
                .whereType<String>()
                .where((s) => s.isNotEmpty)
                .toList();
          }
          if (inferred) _rule['inferredDetail'] = true;
          _name.text = _source(l, _rule);
          if (sample['page'] == 'detail') _rule['mode'] = 'silent';
        }
        if (sample['pickedFields'] case final RuleMap picks) {
          _applyPicks(picks);
        } else if (first) {
          for (final field in _labels.keys) {
            // A receipt category narrows matching. Only bind it on explicit
            // selection, even when a timed sample offers a single candidate.
            if (field == 'category' || field == 'note') continue;
            final options = _candidates(field);
            if (options.length == 1) {
              _fields[field] = options.single['selector'];
            }
          }
          _setChannel(_selected('channel')?['value'] ?? '');
        }
      });
      _expiry?.cancel();
      _expiry = Timer(
          ttl - Duration(milliseconds: age.clamp(0, ttl.inMilliseconds)), () {
        if (!mounted) return;
        ++_generation;
        setState(() {
          _sample = null;
          _preview = null;
          _error = l.pageRulesSampleExpired;
        });
      });
      await _tryPreview(secondTrial: true);
    } catch (_) {
      if (mounted && id == _generation) {
        setState(() {
          _waiting = false;
          _error = l.pageProbeFailed;
        });
      }
    }
  }

  RuleMap get _serialized => {
        ..._rule,
        if (_reviewOnly) ...{
          'verified': false,
          'sampleHash': '',
          if (_rule['mode'] == 'auto') 'mode': 'notify',
        },
        'name': _name.text.trim(),
        'keyword': _keyword.text.trim(),
        if (_noteText.text.trim().isNotEmpty)
          'defaultNote': _noteText.text.trim()
        else
          'defaultNote': '',
      };

  Future<void> _tryPreview({bool secondTrial = false}) async {
    if (_sample == null || !mounted || _invalidChannel) return;
    _debounce?.cancel();
    final id = ++_generation;
    try {
      final result =
          await PageRulesChannel.preview({..._serialized, 'enabled': true});
      if (!mounted || id != _generation) return;
      final hash = _sample!['sampleHash'] as String;
      setState(() {
        _preview = result;
        _error = null;
        if (_rule['page'] != 'success' ||
            _defaultAccount ||
            !_hasChannel ||
            result['safe'] != true ||
            hash.isEmpty ||
            _account == null ||
            _category == null ||
            _channelKey(_rule['channel']) !=
                _channelKey(result['channel'] ?? '')) {
          _resetVerification();
        } else {
          if (secondTrial && _trial) {
            _sameSample = _rule['sampleHash'] == hash && !_verified;
            if (_rule['sampleHash'] != hash) _rule['verified'] = true;
          }
          _rule['sampleHash'] = hash;
        }
      });
    } catch (_) {
      if (mounted && id == _generation) {
        setState(() {
          _preview = null;
          _error = l.pageProbeFailed;
          _resetVerification();
        });
      }
    }
  }

  void _change(VoidCallback edit) {
    ++_generation;
    setState(() {
      _dirty = true;
      edit();
      _resetVerification();
      _preview = null;
    });
    _debounce?.cancel();
    if (_sample != null) {
      _debounce = Timer(const Duration(milliseconds: 180), _tryPreview);
    }
  }

  Future<void> _pickField(String field) async {
    final rows = _candidates(field);
    final result = await showBeeSheet<RuleMap>(context,
        title: _labels[field]!,
        child: ListView(shrinkWrap: true, children: [
          if (!_required(field))
            BeeMenuRow(
                title: l.pageRulesUnbound,
                selected: _fields[field] == null,
                onTap: () => Navigator.pop(context, <String, dynamic>{})),
          if (rows.isEmpty) _Hint(l.pageRulesNoCandidate),
          for (final row in rows)
            BeeMenuRow(
                key: ValueKey('candidate-${row['selector']}'),
                title: row['value'],
                subtitle: row['label'] == '' ? null : row['label'],
                selected: row['selector'] == _fields[field],
                onTap: () => Navigator.pop(context, row)),
        ]));
    if (result == null || !mounted) return;
    _change(() {
      if (result.isEmpty) {
        _fields.remove(field);
      } else {
        _fields[field] = result['selector'];
      }
      if (field == 'channel') _setChannel(result['value'] ?? '');
      if (field == 'category') _bindReceiptCategory();
    });
  }

  void _bind(String field, RuleMap? row) {
    _rule['${field}Id'] = row?['id'] ?? 0;
    _rule['${field}Key'] = row?['key'] ?? '';
    if (field == 'account') {
      if (row == null) {
        _rule.remove('defaultAccount');
      } else if (_isCustom && !_hasChannel) {
        _rule['defaultAccount'] = true;
      }
    }
    if (field == 'ledger') {
      _rule['currency'] = row?['currency'] ?? 'CNY';
      _bind('account', null);
      _bind('category', null);
    }
  }

  Future<void> _pickDestination(
      String field, String title, List<RuleMap> rows) async {
    final selected = _choice(rows, _rule, field);
    final result = await showBeeSheet<RuleMap>(context,
        title: title,
        child: ListView.builder(
            shrinkWrap: true,
            itemCount: rows.length + 1,
            itemBuilder: (_, i) {
              if (i == rows.length) {
                if (field == 'account') {
                  return BeeMenuRow(
                      title: l.pageRulesNoAccount,
                      selected: selected == null,
                      onTap: () => Navigator.pop(context, <String, dynamic>{}));
                }
                return rows.isEmpty
                    ? _Hint(l.pageRulesNoOptions)
                    : const SizedBox.shrink();
              }
              final row = rows[i];
              return BeeMenuRow(
                  title: row['name'],
                  key: ValueKey('choose-$field-${row['id']}'),
                  selected: selected == row,
                  onTap: () => Navigator.pop(context, row));
            }));
    if (!mounted || result == null || identical(result, selected)) return;
    _change(() => _bind(field, result.isEmpty ? null : result));
  }

  Future<void> _pickAction() async {
    final result = await _pickMode(context, _rule['mode'],
        allowInherit: true, allowAuto: !_reviewOnly);
    if (result != null && mounted) {
      setState(() {
        _dirty = true;
        _rule['mode'] = result;
      });
    }
  }

  Future<void> _exit() async {
    if (_busy) return;
    if ((_dirty || _waiting) &&
        !await showBeeConfirm(context,
            title: l.pageRulesDiscard,
            message: l.pageRulesDiscardHint,
            confirmLabel: l.commonConfirm,
            cancelLabel: l.commonCancel,
            danger: true)) {
      return;
    }
    if (!mounted) return;
    if (_picked) {
      // The rules list refreshes before this route is disposed.
      setState(() => _busy = true);
      await _cancelNative();
      _sample = null;
    }
    if (mounted) Navigator.pop(context, false);
  }

  Future<void> _save({bool delete = false}) async {
    if (_busy || _waiting) return;
    if (delete) {
      if (!await showBeeConfirm(context,
          title: l.pageRulesDelete,
          message: l.pageRulesDeleteHint,
          confirmLabel: l.commonDelete,
          cancelLabel: l.commonCancel,
          danger: true)) {
        return;
      }
    } else {
      if (_invalidChannel || _conflict) {
        showBeeToast(context,
            _invalidChannel ? l.pageRulesChannelInvalid : l.pageRulesDuplicate,
            tone: BeeTone.warning);
        return;
      }
      if (_sample != null) {
        setState(() => _busy = true);
        await _tryPreview();
        if (!mounted) return;
        setState(() => _busy = false);
      }
      if (_account != null && !_defaultAccount && !_hasChannel) {
        if (_isCustom) {
          _rule['defaultAccount'] = true;
        } else {
          showBeeToast(context, l.pageRulesNoChannel, tone: BeeTone.warning);
          return;
        }
      }
      if (!_hasReceipt ||
          _fields['amount'] == null ||
          (_fields['category'] != null && _rule['receiptCategory'] == null) ||
          (_inferredDetail && _fields['time'] == null) ||
          (_defaultAccount && _account == null) ||
          _name.text.trim().isEmpty ||
          _category == null ||
          (_rule['accountId'] != 0 && _account == null) ||
          (_sample != null && !_previewValid) ||
          (!_isCustom &&
              _keyword.text.trim().isNotEmpty &&
              _fields['merchant'] == null)) {
        showBeeToast(context, l.pageRulesInvalid, tone: BeeTone.warning);
        return;
      }
      if (_modeValue == 'auto' && _verified && !await _confirmAuto(context)) {
        return;
      }
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final latest = await PageRulesChannel.state();
      final choices = await widget.operation({'op': 'options'});
      final ledger = _choice(ruleRows(choices['ledgers']), _rule, 'ledger');
      final valid = ledger != null &&
          _choice(ruleRows(ledger['categories']), _rule, 'category') != null &&
          (_rule['accountId'] == 0 ||
              _choice(ruleRows(ledger['accounts']), _rule, 'account') != null);
      if (!mounted) return;
      final unchanged = latest.consented &&
          jsonEncode(latest.settings) == jsonEncode(widget.settings) &&
          choices['owner'] == _rule['owner'] &&
          (delete || valid);
      if (unchanged &&
          await PageRulesChannel.save({
            ...latest.settings,
            'rules': [
              for (final r in latest.rules)
                if (r['id'] != _rule['id']) r,
              if (!delete) _serialized,
            ]
          })) {
        if (mounted) Navigator.pop(context, !delete);
        return;
      }
      if (mounted) {
        showBeeToast(context, l.pageRulesChanged, tone: BeeTone.warning);
      }
    } catch (_) {
      if (mounted) {
        showBeeToast(context, l.pageProbeFailed, tone: BeeTone.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _captureCard() => _Group([
        if (!_hasReceipt) ...[
          _Hint(l.pageRulesReceiptChecklist),
          _Hint(l.pageRulesLocalChecklist),
        ] else
          _Hint(_source(l, _rule)),
        if (_inferredDetail)
          _Hint(l.pageRulesInferredDetailHint, warning: true)
        else if (_rule['page'] == 'detail')
          _Hint(l.pageRulesDetailsHint),
        if (_error != null) _Hint(_error!, warning: true),
        if (_waiting) ...[
          _Hint(_tile ? l.pageRulesWaiting : l.pageRulesWaitingTimer),
          BeeButton(
              label: l.commonCancel,
              kind: BeeButtonKind.secondary,
              onPressed: () async {
                ++_generation;
                _poll?.cancel();
                await _cancelNative();
                if (mounted) setState(() => _waiting = false);
              }),
        ] else if (_picked)
          _Hint(l.pageRulesPickedApplied)
        else if (widget.copy && _showFieldsFirst)
          _Hint(l.pageRulesCopyHint)
        else if (!_showFieldsFirst)
          ..._captureActions(),
      ], title: l.pageRulesSource);

  List<Widget> _captureActions() => [
        _Hint(l.pageRulesTileHint),
        BeeButton(
            key: const ValueKey('rules-tile'),
            label: l.pageRulesArmTile,
            icon: const BeeLineIcon('Grid2x2', size: 18),
            onPressed: () => _capture(0)),
        _Hint(l.pageRulesCaptureHint),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final s in [5, 10, 20, 30])
            BeeChoiceChip(
                label: l.pageProbeSeconds(s),
                selected: s == _seconds,
                compact: true,
                onSelected: (_) => setState(() => _seconds = s)),
        ]),
        const SizedBox(height: 8),
        BeeButton(
            key: const ValueKey('rules-capture'),
            label: _trial ? l.pageRulesCheckAgain : l.pageRulesCapture,
            kind: BeeButtonKind.secondary,
            onPressed: () => _capture(_seconds)),
      ];

  Widget _field(String field, String title) {
    final selected = _selected(field);
    final value = selected != null
        ? [
            if ((selected['label'] ?? '').isNotEmpty) selected['label'],
            selected['value'],
          ].join(' · ')
        : _fields[field] == null
            ? (_required(field) ? l.pageRulesChoose : l.pageRulesUnbound)
            : _sample == null
                ? l.pageRulesBound
                : l.pageRulesMissing;
    final saved = field == 'category' && _sample == null
        ? _rule['receiptCategory'] as String?
        : null;
    return BeeMenuRow(
        key: ValueKey('field-$field'),
        title: title,
        subtitle: saved ?? value,
        onTap: _sample == null ? null : () => _pickField(field));
  }

  Widget _target(String field, String title, List<RuleMap> rows) {
    final selected = _choice(rows, _rule, field);
    return BeeMenuRow(
        key: ValueKey('destination-$field'),
        title: title,
        subtitle: selected?['name'] ??
            ((_rule['${field}Id'] ?? 0) != 0
                ? l.pageRulesMissing
                : field == 'account'
                    ? l.pageRulesNoAccount
                    : l.pageRulesChoose),
        onTap: field != 'ledger' && _ledger == null
            ? null
            : () => _pickDestination(field, title, rows));
  }

  Widget _previewCard() {
    final preview = _preview;
    final time = preview?['occurredAt'] ?? 0;
    return _Group([
      if (preview != null && _previewValid) ...[
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11),
            child: Text(_price(preview['amountCents']),
                style: const TextStyle(
                    fontSize: 25, fontWeight: FontWeight.bold))),
        _Hint([
          if (_rule['receiptCategory'] != null && _category != null)
            "${_rule['receiptCategory']} → ${_category!['name']}",
          preview['merchant'],
          if ((preview['note'] as String?)?.isNotEmpty == true)
            preview['note']
          else if (_noteText.text.trim().isNotEmpty)
            _noteText.text.trim(),
          preview['channel'],
          if (time is int && time > 0)
            DateFormat('yyyy-MM-dd HH:mm')
                .format(DateTime.fromMillisecondsSinceEpoch(time)),
          _ledger?['name'],
          if (_rule['receiptCategory'] == null) _category?['name'],
          _account?['name'],
        ].whereType<String>().where((s) => s.isNotEmpty).join(' · ')),
        if (preview['safe'] != true &&
            !(preview['reason'] == 'channel' && _defaultAccount) &&
            !(preview['reason'] == 'history' && _rule['page'] == 'detail'))
          _Hint(_issue(l, preview['reason']), warning: true),
      ] else if (preview != null)
        _Hint(
            preview.isEmpty ? l.pageRulesNoMatch : _issue(l, preview['reason']),
            warning: true),
      if (_sameSample) _Hint(l.pageRulesSameSample, warning: true),
      if (_verified)
        BeeStatus(label: l.pageRulesVerified, tone: BeeTone.success)
      else if (_trial)
        _Hint(l.pageRulesVerifyHint)
      else if (!_reviewOnly)
        _Hint(l.pageRulesReviewOnly),
    ], title: l.pageRulesPreview);
  }

  @override
  Widget build(BuildContext context) => PopScope<bool>(
      canPop: !_busy && !_dirty && !_waiting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: AbsorbPointer(
          absorbing: _busy,
          child: _Scaffold(
              title: widget.copy
                  ? l.pageRulesCopy
                  : widget.initial == null
                      ? l.pageRulesAdd
                      : l.pageRulesEdit,
              children: [
                _captureCard(),
                if (_hasReceipt && !_waiting) ...[
                  _Group([
                    BeeField(
                        label: l.pageRulesName,
                        key: const ValueKey('rules-name'),
                        controller: _name,
                        maxLength: 40,
                        onChanged: (_) => setState(() => _dirty = true)),
                    BeeField(
                        label: l.pageRulesKeyword,
                        key: const ValueKey('rules-keyword'),
                        controller: _keyword,
                        maxLength: 40,
                        onChanged: (_) => _change(() {})),
                    _Hint(l.pageRulesBindingsHint),
                    for (final entry in _labels.entries) ...[
                      _field(entry.key, entry.value),
                      if (entry.key == 'category' &&
                          _fields['category'] != null)
                        _Hint(l.pageRulesReceiptCategoryHint),
                      if (entry.key == 'channel' &&
                          _fields['channel'] != null) ...[
                        BeeField(
                            key: const ValueKey('rules-channel'),
                            label: l.pageRulesExpectedChannel,
                            controller: _channelText,
                            minLines: 1,
                            maxLines: 2,
                            textInputAction: TextInputAction.done,
                            onChanged: (value) => _change(
                                () => _setChannel(value, typing: true))),
                        _Hint(
                            _invalidChannel
                                ? l.pageRulesChannelInvalid
                                : l.pageRulesChannelHint,
                            warning: _invalidChannel),
                        if (_sampleChannel case final String channel)
                          TextButton(
                              key: const ValueKey('rules-use-sample-channel'),
                              onPressed: () =>
                                  _change(() => _setChannel(channel)),
                              child: Text(l.pageRulesUseSampleChannel)),
                      ],
                      if (entry.key == 'amount' &&
                          _selected('amount') != null &&
                          !_paid)
                        _Hint(l.pageRulesCheckAmount, warning: true),
                    ],
                  ], title: l.pageRulesBindings),
                  _Group([
                    if (_ledgers.isEmpty)
                      _Hint(l.pageRulesLedgerEmpty, warning: true),
                    _Hint(l.pageRulesLocalChecklist),
                    _target('ledger', l.transactionReceiptLedger, _ledgers),
                    _target('category', l.importFieldCategory,
                        ruleRows(_ledger?['categories'])),
                    _target('account', l.importFieldAccount,
                        ruleRows(_ledger?['accounts'])),
                    BeeField(
                        key: const ValueKey('rules-default-note'),
                        label: l.importFieldNote,
                        hint: l.commonNoteHint,
                        controller: _noteText,
                        maxLength: 100,
                        onChanged: (_) => setState(() => _dirty = true)),
                    if (_ledger != null) ...[
                      if (_account != null)
                        BeeToggleRow(
                            key: const ValueKey('rules-default-account'),
                            title: l.pageRulesDefaultAccount,
                            subtitle: l.pageRulesDefaultAccountHint,
                            value: _defaultAccount,
                            onChanged: (enabled) => _change(() {
                                  if (enabled) {
                                    _rule['defaultAccount'] = true;
                                    if (!_isCustom && _rule['mode'] == 'auto') {
                                      _rule['mode'] = 'notify';
                                    }
                                  } else {
                                    _rule.remove('defaultAccount');
                                  }
                                })),
                      if (!_defaultAccount && _hasChannel && _account != null)
                        _Hint(l.pageRulesMappedAccount(
                            _rule['channel'], _account!['name']))
                      else if (!_defaultAccount)
                        _Hint(_hasChannel
                            ? '${_rule['channel']} · ${l.pageRulesAccountHint}'
                            : l.pageRulesNoChannel),
                    ],
                  ], title: l.pageRulesDestination),
                  if (_preview != null || !_reviewOnly) _previewCard(),
                  _Group([
                    BeeMenuRow(
                        title: l.pageRulesAction,
                        key: const ValueKey('rules-action'),
                        subtitle: [
                          _mode(l, _rule['mode']),
                          if (_rule['mode'] == 'inherit') _mode(l, _modeValue)
                        ].join(' · '),
                        onTap: _pickAction),
                    if (_modeValue == 'auto' && !_verified)
                      _Hint(l.pageRulesAutoBlocked, warning: true),
                    if (_modeValue == 'auto' &&
                        widget.options['reviewRequired'] == true)
                      _Hint(l.pageRulesGlobalReview, warning: true),
                    BeeToggleRow(
                        title: l.pageRulesActive,
                        value: _rule['enabled'],
                        onChanged: (v) => setState(() {
                              _dirty = true;
                              _rule['enabled'] = v;
                            })),
                  ]),
                  if (_conflict) _Hint(l.pageRulesDuplicate, warning: true),
                  BeeButton(
                      key: const ValueKey('rules-save'),
                      label: l.commonSave,
                      onPressed: _save),
                  if (_showFieldsFirst) _Group(_captureActions()),
                  if (widget.initial != null && !widget.copy)
                    TextButton(
                        key: const ValueKey('rules-delete'),
                        onPressed: () => _save(delete: true),
                        child: Text(l.pageRulesDelete,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error))),
                ],
              ])));
}
