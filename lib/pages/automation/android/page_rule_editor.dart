part of 'page_rules_page.dart';

/// Temporary candidates are kept separate from the rule. Only structural
/// selectors, the expected payment method and a trial digest are persisted.
class _RuleEditor extends StatefulWidget {
  const _RuleEditor(
      {required this.initial,
      required this.settings,
      required this.options,
      required this.operation});
  final RuleMap? initial;
  final RuleMap settings, options;
  final RuleOperation operation;
  @override
  State<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<_RuleEditor> with WidgetsBindingObserver {
  AppLocalizations get l => AppLocalizations.of(context);
  late final _name = TextEditingController(text: widget.initial?['name']);
  late final _keyword = TextEditingController(text: widget.initial?['keyword']);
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
  Timer? _poll, _expiry, _debounce;
  String? _error;
  bool get _verified => _rule['verified'] == true;
  bool get _trial => _rule['sampleHash']?.isNotEmpty == true;
  String get _modeValue => _ruleMode(_rule, widget.settings);
  bool get _previewValid => (_preview?['amountCents'] ?? 0) > 0;
  bool get _hasReceipt => _rule['app'] != null;
  Map<String, String> get _labels => {
        'amount': l.pageProbePaid,
        'merchant': l.pageProbeMerchant,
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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _debounce?.cancel();
    _expiry?.cancel();
    _name.dispose();
    _keyword.dispose();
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
    if (state == AppLifecycleState.resumed && _waiting) {
      _readCapture(_generation);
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

  Future<void> _readCapture(int id) async {
    try {
      final state = await PageRulesChannel.state(includeSample: true);
      if (!mounted || id != _generation || !_waiting) return;
      if (state.capturing) {
        _schedule(id);
        return;
      }
      final sample = state.sample;
      if (sample == null ||
          !state.ready ||
          sample['sampleHash'] is! String ||
          (_hasReceipt &&
              (_rule['app'] != sample['app'] ||
                  _rule['page'] != sample['page']))) {
        setState(() {
          _waiting = false;
          _error = sample == null && state.issue.isNotEmpty
              ? _issue(l, state.issue)
              : l.pageRulesCaptureFailed;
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
          _rule['page'] = sample['page'];
          _name.text = _source(l, _rule);
          if (sample['page'] == 'detail') _rule['mode'] = 'silent';
          for (final field in _labels.keys) {
            final options = _candidates(field);
            if (options.length == 1) {
              _fields[field] = options.single['selector'];
            }
          }
          _rule['channel'] = _selected('channel')?['value'] ?? '';
        }
      });
      _expiry?.cancel();
      final now = DateTime.now().millisecondsSinceEpoch;
      final age = now - (sample['capturedAt'] as int? ?? now);
      const ttl = Duration(minutes: 5);
      _expiry = Timer(
          ttl - Duration(milliseconds: age.clamp(0, ttl.inMilliseconds)), () {
        if (!mounted) return;
        ++_generation;
        setState(() {
          _sample = null;
          _preview = null;
          _error = l.pageRulesCaptureFailed;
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
        'name': _name.text.trim(),
        'keyword': _keyword.text.trim(),
      };

  Future<void> _tryPreview({bool secondTrial = false}) async {
    if (_sample == null || !mounted) return;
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
            result['safe'] != true ||
            hash.isEmpty ||
            _account == null ||
            _category == null ||
            _rule['channel'] != result['channel']) {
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
          if (field != 'amount')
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
      if (field == 'channel' && _rule['channel'] != result['value']) {
        _rule['channel'] = result['value'] ?? '';
        _bind('account', null);
      }
    });
  }

  void _bind(String field, RuleMap? row) {
    _rule['${field}Id'] = row?['id'] ?? 0;
    _rule['${field}Key'] = row?['key'] ?? '';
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
        allowInherit: true, allowAuto: _rule['page'] == 'success');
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
      if (_sample != null) {
        setState(() => _busy = true);
        await _tryPreview();
        if (!mounted) return;
        setState(() => _busy = false);
      }
      if (!_hasReceipt ||
          _fields['amount'] == null ||
          _name.text.trim().isEmpty ||
          _category == null ||
          (_rule['accountId'] != 0 && _account == null) ||
          (_sample != null && !_previewValid) ||
          (_keyword.text.trim().isNotEmpty && _fields['merchant'] == null)) {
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
        if (_hasReceipt) _Hint(_source(l, _rule)),
        if (_rule['page'] == 'detail') _Hint(l.pageRulesDetailsHint),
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
        ] else ...[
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
              onPressed: () => _capture(_seconds)),
          const SizedBox(height: 8),
          BeeButton(
              key: const ValueKey('rules-tile'),
              label: l.pageRulesArmTile,
              kind: BeeButtonKind.secondary,
              icon: const BeeLineIcon('Grid2x2', size: 18),
              onPressed: () => _capture(0)),
        ],
      ], title: l.pageRulesSource);

  Widget _field(String field, String title) {
    final selected = _selected(field);
    final value = selected != null
        ? [
            if ((selected['label'] ?? '').isNotEmpty) selected['label'],
            selected['value'],
          ].join(' · ')
        : _fields[field] == null
            ? (field == 'amount' ? l.pageRulesChoose : l.pageRulesUnbound)
            : _sample == null
                ? (field == 'channel' ? _rule['channel'] : l.pageRulesBound)
                : l.pageRulesMissing;
    return BeeMenuRow(
        key: ValueKey('field-$field'),
        title: title,
        subtitle: value,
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
        onTap: () => _pickDestination(field, title, rows));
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
          preview['merchant'],
          preview['channel'],
          if (time is int && time > 0)
            DateFormat('yyyy-MM-dd HH:mm')
                .format(DateTime.fromMillisecondsSinceEpoch(time)),
          _ledger?['name'],
          _category?['name'],
          _account?['name'],
        ].whereType<String>().where((s) => s.isNotEmpty).join(' · ')),
        if (preview['safe'] != true)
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
      else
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
              title: widget.initial == null ? l.pageRulesAdd : l.pageRulesEdit,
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
                        controller: _keyword,
                        maxLength: 40,
                        onChanged: (_) => _change(() {})),
                    _Hint(l.pageRulesBindingsHint),
                    for (final entry in _labels.entries)
                      _field(entry.key, entry.value),
                  ], title: l.pageRulesBindings),
                  _Group([
                    if (_ledgers.isEmpty)
                      _Hint(l.pageRulesLedgerEmpty, warning: true),
                    _target('ledger', l.transactionReceiptLedger, _ledgers),
                    if (_ledger != null) ...[
                      _target('category', l.importFieldCategory,
                          ruleRows(_ledger!['categories'])),
                      _target('account', l.importFieldAccount,
                          ruleRows(_ledger!['accounts'])),
                      _Hint([
                        if (_rule['channel'] != '') _rule['channel'],
                        l.pageRulesAccountHint
                      ].join(' · ')),
                    ],
                  ], title: l.pageRulesDestination),
                  _previewCard(),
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
                  BeeButton(
                      key: const ValueKey('rules-save'),
                      label: l.commonSave,
                      onPressed: _save),
                  if (widget.initial != null)
                    TextButton(
                        key: const ValueKey('rules-delete'),
                        onPressed: () => _save(delete: true),
                        child: Text(l.pageRulesDelete,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error))),
                ],
              ])));
}
