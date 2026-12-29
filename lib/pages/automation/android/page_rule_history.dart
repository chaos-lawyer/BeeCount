part of 'page_rules_page.dart';

String _price(int cents) => '¥${(cents / 100).toStringAsFixed(2)}';

class _RuleHistory extends StatefulWidget {
  const _RuleHistory({required this.operation});
  final RuleOperation operation;
  @override
  State<_RuleHistory> createState() => _RuleHistoryState();
}

class _RuleHistoryState extends State<_RuleHistory>
    with WidgetsBindingObserver {
  AppLocalizations get l => AppLocalizations.of(context);
  List<RuleMap>? _items;
  bool _failed = false, _busy = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) _refresh();
  }

  Future<void> _refresh() async {
    final id = ++_generation;
    try {
      final data = await widget.operation({'op': 'history'});
      if (!mounted || id != _generation) return;
      setState(() {
        _failed = data['items'] is! List;
        _items = ruleRows(data['items']);
      });
    } catch (_) {
      if (mounted && id == _generation) setState(() => _failed = true);
    }
  }

  Future<void> _run(String op, RuleMap item) async {
    if (_busy) return;
    if (op == 'undo' &&
        !await showBeeConfirm(context,
            title: l.pageRuleUndo,
            message: l.pageRuleUndoQuestion,
            confirmLabel: l.pageRuleUndo,
            cancelLabel: l.commonCancel,
            danger: true)) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final result =
          await widget.operation({'op': op, 'taskId': item['taskId']});
      if (!mounted) return;
      final expected =
          {'confirm': 'booked', 'ignore': 'ignored', 'undo': 'undone'}[op];
      if (result['status'] != expected) {
        showBeeToast(context,
            op == 'undo' ? l.pageRuleUndoFailed : _issue(l, result['reason']),
            tone: BeeTone.warning);
      }
    } catch (_) {
      if (mounted) {
        showBeeToast(context, l.pageProbeFailed, tone: BeeTone.error);
      }
    } finally {
      if (mounted) {
        await _refresh();
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  Future<void> _open(RuleMap item) async {
    await Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (_) => AiTaskCenterPage(
                initialTab: item['status'] == 'pending'
                    ? AiTaskCenterTab.pending
                    : AiTaskCenterTab.done,
                focusTaskId: item['taskId'])));
    if (mounted) await _refresh();
  }

  Widget _item(RuleMap item) {
    final status = switch (item['status']) {
      'booked' => l.pageRulesResult,
      'undone' => l.pageRulesUndone,
      'ignored' => l.pageRulesIgnored,
      _ => l.aiTaskTabPending,
    };
    final captured = item['capturedAt'];
    return _Group([
      BeeMenuRow(
          title: [_price(item['amountCents']), item['merchant'], status]
              .whereType<String>()
              .where((e) => e.isNotEmpty)
              .join(' · '),
          subtitle: [
            _source(l, item),
            if (captured is int)
              DateFormat('MM-dd HH:mm')
                  .format(DateTime.fromMillisecondsSinceEpoch(captured)),
            item['category'],
            item['account']
          ].whereType<String>().where((e) => e.isNotEmpty).join(' · '),
          onTap: _busy ? null : () => _open(item)),
      if (item['status'] == 'pending') ...[
        if (item['canConfirm'] != true)
          _Hint(_issue(l, item['reason']), warning: true),
        Wrap(spacing: 8, runSpacing: 6, children: [
          if (item['canConfirm'] == true)
            BeeButton(
                label: l.pageRulesConfirm,
                compact: true,
                onPressed: _busy ? null : () => _run('confirm', item))
          else
            BeeButton(
                label: l.aiTaskTabPending,
                compact: true,
                onPressed: _busy ? null : () => _open(item)),
          TextButton(
              onPressed: _busy ? null : () => _run('ignore', item),
              child: Text(l.pageRulesIgnore)),
        ]),
      ] else if (item['canUndo'] == true)
        TextButton(
            onPressed: _busy ? null : () => _run('undo', item),
            child: Text(l.pageRuleUndo)),
    ]);
  }

  @override
  Widget build(BuildContext context) => _Scaffold(
          title: l.pageRulesHistory,
          refresh: _busy ? null : _refresh,
          children: [
            if (_failed)
              _Hint(l.pageProbeFailed, warning: true)
            else if (_items == null)
              _Hint(l.pageProbeRefresh)
            else if (_items!.isEmpty)
              _Hint(l.pageRulesNoHistory)
            else
              for (final item in _items!) _item(item),
          ]);
}
