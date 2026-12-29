import 'dart:async';
import 'dart:convert';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/automation/page_rule_ledger.dart';
import '../../ai/task_center/ai_task_center_page.dart';
import 'bindings/page_rules_channel.dart';
import 'page_probe_page.dart';

part 'page_rule_editor.dart';
part 'page_rule_history.dart';

class PageRulesPage extends StatefulWidget {
  const PageRulesPage({super.key, this.operation});

  final RuleOperation? operation;

  @override
  State<PageRulesPage> createState() => _PageRulesPageState();
}

class _PageRulesPageState extends State<PageRulesPage>
    with WidgetsBindingObserver {
  PageRulesSnapshot? _state;
  RuleMap _options = {};
  bool _failed = false, _busy = false;
  int _generation = 0;
  AppLocalizations get l => AppLocalizations.of(context);
  RuleOperation get _operation =>
      widget.operation ??
      PageRuleLedger(ProviderScope.containerOf(context, listen: false)).handle;
  List<RuleMap> get _rules =>
      _state!.rules.where((e) => e['owner'] == _options['owner']).toList();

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
    if (state == AppLifecycleState.resumed &&
        !_busy &&
        ModalRoute.of(context)?.isCurrent == true) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final id = ++_generation;
    try {
      final snapshot = await PageRulesChannel.state();
      if (!mounted || id != _generation) return;
      final options = await _operation({'op': 'options'});
      if (!mounted || id != _generation) return;
      setState(() {
        _state = snapshot;
        _options = options;
        _failed = false;
      });
    } catch (_) {
      if (mounted && id == _generation) setState(() => _failed = true);
    }
  }

  Future<bool> _run(Future<bool> Function() action, {String? message}) async {
    if (_busy) return false;
    ++_generation;
    setState(() => _busy = true);
    try {
      if (await action()) return true;
    } catch (_) {
      // The error can contain private receipt data. Do not log it.
    } finally {
      if (mounted) {
        await _refresh();
        if (mounted) setState(() => _busy = false);
      }
    }
    if (mounted) {
      showBeeToast(context, message ?? l.pageProbeFailed,
          tone: BeeTone.warning);
    }
    return false;
  }

  Future<bool> _save(RuleMap patch) => _run(() async {
        final before = _state!;
        final latest = await PageRulesChannel.state();
        if (!latest.consented ||
            jsonEncode(before.settings) != jsonEncode(latest.settings)) {
          return false;
        }
        return PageRulesChannel.save({...latest.settings, ...patch});
      }, message: l.pageRulesChanged);

  Future<void> _consent(bool allow) async {
    final ok = await showBeeConfirm(context,
        title: allow ? l.pageRulesConsent : l.pageRulesRevoke,
        message: allow ? l.pageRulesDisclosure : l.pageRulesRevokeMessage,
        danger: !allow,
        confirmLabel: allow ? l.pageProbeAgree : l.pageRulesRevoke,
        cancelLabel: l.commonCancel);
    if (!ok || !mounted) return;
    await _run(() async {
      if (!allow) return PageRulesChannel.run('revoke');
      if (!await PageRulesChannel.run('consent')) return false;
      return _state!.connected || await PageRulesChannel.run('accessibility');
    });
  }

  Future<void> _open(Widget child) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => child));
    if (mounted) await _refresh();
  }

  Future<void> _edit([RuleMap? rule]) async {
    if (_busy) return;
    final snapshot = _state!;
    final changed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => _RuleEditor(
                initial: rule,
                settings: snapshot.settings,
                options: _options,
                operation: _operation)));
    if (!mounted) return;
    await _refresh();
    if (mounted && changed == true) {
      showBeeToast(
          context,
          _state?.settings['enabled'] == true
              ? l.commonSaved
              : l.pageRulesWaitingEnable,
          tone: BeeTone.success);
    }
  }

  Future<void> _defaultMode() async {
    final mode =
        await _pickMode(context, _state!.settings['mode'], allowInherit: false);
    if (!mounted || mode == null || mode == _state!.settings['mode']) return;
    if (mode == 'auto' && !await _confirmAuto(context)) return;
    if (mounted) await _save({'mode': mode});
  }

  Widget _access(PageRulesSnapshot s) => _Group([
        if (!s.consented) ...[
          _Hint(l.pageRulesSubtitle),
          BeeButton(
              key: const ValueKey('rules-consent'),
              label: l.pageRulesEnable,
              onPressed: _busy ? null : () => _consent(true))
        ] else ...[
          BeeToggleRow(
              key: const ValueKey('rules-enable'),
              title: l.pageRulesEnable,
              value: s.settings['enabled'],
              subtitle: s.settings['enabled'] ? l.pageRulesOn : l.pageRulesOff,
              onChanged: _busy ? null : (v) => _save({'enabled': v})),
          if (!s.connected)
            BeeMenuRow(
                title: l.pageRulesPermission,
                subtitle: l.pageRulesPermissionHint,
                leading: const BeeLineIcon('ShieldCheck', size: 20),
                onTap: _busy
                    ? null
                    : () => _run(() => PageRulesChannel.run('accessibility'))),
          if (!s.notifications)
            BeeMenuRow(
                key: const ValueKey('rules-notifications'),
                title: l.pageRulesNotifications,
                subtitle: l.pageRulesNoNotifications,
                leading: const BeeLineIcon('Bell', size: 20),
                onTap: _busy
                    ? null
                    : () => _run(() => PageRulesChannel.run('notifications'))),
          if (s.issue.isNotEmpty)
            _Hint('${l.pageRulesIssue} · ${_issue(l, s.issue)}', warning: true),
        ],
      ]);

  Widget _prefs(PageRulesSnapshot s) => _Group([
        BeeMenuRow(
            key: const ValueKey('rules-mode'),
            title: l.pageRulesDefault,
            subtitle: _mode(l, s.settings['mode']),
            divider: true,
            onTap: _busy ? null : _defaultMode),
        BeeToggleRow(
            title: l.pageRulesBookedNotify,
            value: s.settings['notifySuccess'],
            onChanged: _busy ? null : (v) => _save({'notifySuccess': v})),
        BeeToggleRow(
            title: l.pageRulesPrivate,
            value: s.settings['hideOnLock'],
            onChanged: _busy ? null : (v) => _save({'hideOnLock': v})),
        if (_options['reviewRequired'] == true)
          _Hint(l.pageRulesGlobalReview, warning: true),
      ], title: l.pageRulesPrefs);

  Widget _rule(RuleMap rule) {
    final ledger = _choice(ruleRows(_options['ledgers']), rule, 'ledger');
    final selected = _ruleMode(rule, _state!.settings);
    return Row(children: [
      Expanded(
          child: BeeMenuRow(
              key: ValueKey('rules-edit-${rule['id']}'),
              title: rule['name'],
              subtitle: [
                _source(l, rule),
                ledger?['name'] ?? l.pageRulesMissing,
                _mode(l, selected),
                if (selected == 'auto' && rule['verified'] != true)
                  l.pageRulesNotVerified,
              ].join(' · '),
              onTap: _busy ? null : () => _edit(rule))),
      Switch(
          key: ValueKey('rules-active-${rule['id']}'),
          value: rule['enabled'] == true,
          onChanged: _busy
              ? null
              : (v) => _save({
                    'rules': [
                      for (final item in _state!.rules)
                        if (identical(rule, item))
                          {...item, 'enabled': v}
                        else
                          item,
                    ]
                  })),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = _state;
    return _Scaffold(
        title: l.pageRulesTitle,
        refresh: _busy ? null : _refresh,
        children: [
          if (_failed)
            BeeSurface(
                child: BeeStatus(
                    label: l.pageProbeFailed,
                    tone: BeeTone.error,
                    action: TextButton(
                        onPressed: _refresh, child: Text(l.helpCenterRetry))))
          else if (s == null)
            BeeSurface(
                child: BeeStatus(label: l.pageProbeRefresh, tone: BeeTone.busy))
          else ...[
            _access(s),
            if (s.consented) ...[
              _Group([
                if (_rules.isEmpty) _Hint(l.pageRulesEmpty),
                for (final r in _rules) _rule(r),
                BeeButton(
                    label: l.pageRulesAdd,
                    key: const ValueKey('rules-add'),
                    icon: const BeeLineIcon('Plus', size: 18),
                    onPressed: _busy || !s.connected ? null : _edit),
              ], title: l.pageRulesList),
              _prefs(s),
            ],
            _Group([
              BeeMenuRow(
                  title: l.pageRulesHistory,
                  subtitle: l.pageRulesHistoryHint,
                  leading: const BeeLineIcon('History', size: 20),
                  divider: true,
                  onTap: () => _open(_RuleHistory(operation: _operation))),
              BeeMenuRow(
                  title: l.pageRulesTaskCenter,
                  leading: const BeeLineIcon('Inbox', size: 20),
                  onTap: () => _open(const AiTaskCenterPage())),
            ], title: l.pageRulesReview),
            _Group([
              if (s.consented)
                BeeMenuRow(
                    title: l.pageProbeTileAdd,
                    subtitle: l.pageRulesTileHint,
                    leading: const BeeLineIcon('Grid2x2', size: 20),
                    onTap: _busy
                        ? null
                        : () => _run(() => PageRulesChannel.run('addTile'),
                            message: l.pageRulesTileHint)),
              BeeMenuRow(
                  title: l.pageProbeTitle,
                  subtitle: l.pageProbeSubtitle,
                  leading: const BeeLineIcon('MousePointerClick', size: 20),
                  onTap: () => _open(const PageProbePage())),
            ]),
            if (s.consented)
              TextButton(
                  onPressed: _busy ? null : () => _consent(false),
                  child: Text(l.pageRulesRevoke)),
          ],
        ]);
  }
}

class _Scaffold extends StatelessWidget {
  const _Scaffold({required this.title, required this.children, this.refresh});
  final String title;
  final List<Widget> children;
  final VoidCallback? refresh;
  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: BeeCardTheme.of(context).canvas,
      body: Column(children: [
        BeePageHeader(title: title, leading: const BackButton(), actions: [
          if (refresh != null)
            BeeIconButton(
                label: AppLocalizations.of(context).pageProbeRefresh,
                icon: const BeeLineIcon('RefreshCw', size: 19),
                onPressed: refresh),
        ]),
        Expanded(child: BeePageBody(eager: true, children: children)),
      ]));
}

class _Group extends StatelessWidget {
  const _Group(this.children, {this.title});
  final String? title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => BeeSurface(
      padding: const EdgeInsets.all(10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null)
          Padding(
              padding: const EdgeInsets.fromLTRB(11, 5, 10, 7),
              child: Text(title!,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600))),
        ...children,
      ]));
}

class _Hint extends StatelessWidget {
  const _Hint(this.text, {this.warning = false});
  final String text;
  final bool warning;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(11, 6, 10, 9),
      child: Text(text,
          style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: warning
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).colorScheme.onSurfaceVariant)));
}

String _source(AppLocalizations l, RuleMap r) => [
      r['app'] == 'wechat' ? l.importBillTypeWechat : l.importBillTypeAlipay,
      r['page'] == 'success' ? l.pageProbeSuccessPage : l.pageProbeDetailPage
    ].join(' · ');

String _mode(AppLocalizations l, Object? mode) => switch (mode) {
      'auto' => l.pageRulesAuto,
      'silent' => l.pageRulesSilent,
      'popup' => l.pageRulesPopup,
      'inherit' => l.pageRulesInherit,
      _ => l.pageRulesNotify,
    };

String _issue(AppLocalizations l, Object? code) => switch (code) {
      'blocked' => l.pageProbeBlocked,
      'timeout' => l.pageProbeTimedOut,
      'empty' => l.pageRulesCaptureFailed,
      'ambiguous' => l.pageRulesAmbiguous,
      'amount' => l.pageRulesAmountIssue,
      'currency' => l.pageRulesCurrency,
      'conflict' => l.pageRulesConflict,
      'changed' => l.pageRulesStructure,
      'notifications' => l.pageRulesNoNotifications,
      'duplicate' => l.aiTaskWarningPossibleDuplicate,
      'time' || 'missingTime' => l.pageRuleTimeWarning,
      'history' => l.pageRulesDetailsHint,
      'channel' || 'mapping' => l.pageRulesAccountHint,
      'error' => l.pageProbeFailed,
      'scope' => l.aiTaskWarningLedgerMissing,
      _ => l.pageRuleReviewWarning,
    };

String _ruleMode(RuleMap rule, RuleMap settings) {
  final mode = rule['mode'] == 'inherit' ? settings['mode'] : rule['mode'];
  return mode == 'auto' && rule['page'] == 'detail' ? 'notify' : mode;
}

Future<String?> _pickMode(BuildContext context, String current,
    {required bool allowInherit, bool allowAuto = true}) {
  final l = AppLocalizations.of(context);
  final entries = {
    if (allowInherit) 'inherit': '',
    'notify': l.pageRulesNotifyHint,
    'silent': l.pageRulesSilentHint,
    'popup': l.pageRulesPopupHint,
    if (allowAuto) 'auto': l.pageRulesAutoHint,
  };
  return showBeeSheet<String>(context,
      title: allowInherit ? l.pageRulesAction : l.pageRulesDefault,
      child: SingleChildScrollView(
          child: Column(children: [
        for (final e in entries.entries)
          BeeMenuRow(
              title: _mode(l, e.key),
              key: ValueKey('mode-${e.key}'),
              subtitle: e.value.isEmpty ? null : e.value,
              selected: e.key == current,
              onTap: () => Navigator.pop(context, e.key)),
      ])));
}

Future<bool> _confirmAuto(BuildContext context) {
  final l = AppLocalizations.of(context);
  return showBeeConfirm(context,
      title: l.pageRulesAuto,
      message: '${l.pageRulesAutoHint}\n\n${l.pageRulesAutoBlocked}',
      confirmLabel: l.commonConfirm,
      cancelLabel: l.commonCancel);
}

RuleMap? _choice(List<RuleMap> values, RuleMap rule, String field) => values
    .where(
        (e) => e['id'] == rule['${field}Id'] && e['key'] == rule['${field}Key'])
    .firstOrNull;
