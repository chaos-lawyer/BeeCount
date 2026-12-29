import 'dart:async';
import 'dart:convert';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';
import 'bindings/page_probe_channel.dart';

class PageProbePage extends StatefulWidget {
  const PageProbePage({super.key});
  @override
  State<PageProbePage> createState() => _PageProbePageState();
}

class _PageProbePageState extends State<PageProbePage>
    with WidgetsBindingObserver {
  ProbeSnapshot? _state;
  bool _failed = false, _busy = false, _visible = true;
  int _request = 0, _seconds = 10;
  Timer? _tick;
  AppLocalizations get l => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    if (!_visible) {
      _tick?.cancel();
    } else if (!_busy) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    _tick?.cancel();
    final request = ++_request;
    try {
      final value = await PageProbeChannel.status();
      if (!mounted || request != _request) return;
      setState(() {
        _state = value;
        _failed = false;
      });
      if (_visible && value.remainingMs > 0) {
        _tick = Timer(const Duration(seconds: 1), _refresh);
      }
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    }
  }

  Future<void> _run(String command, [Map<String, Object>? args]) async {
    if (_busy) return;
    _tick?.cancel();
    ++_request;
    setState(() => _busy = true);
    try {
      final result = await PageProbeChannel.invoke(command, args);
      if (!mounted) return;
      if (command == 'grantConsent') {
        await PageProbeChannel.invoke('openSettings');
      } else if (result == false) {
        showBeeToast(
            context,
            command == 'addTile'
                ? (appFlavor == 'rules'
                    ? l.pageRulesTileHint
                    : l.pageProbeTileManual)
                : l.pageProbeFailed,
            tone: BeeTone.warning);
      }
    } catch (_) {
      if (mounted) {
        showBeeToast(context, l.pageProbeFailed, tone: BeeTone.error);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _refresh();
      }
    }
  }

  Future<void> _confirm(String command) async {
    final grant = command == 'grantConsent', clear = command == 'clear';
    final yes = await showBeeConfirm(context,
        title: grant
            ? l.pageProbeConsentTitle
            : clear
                ? l.pageProbeHistory
                : l.pageProbeRevoke,
        message: grant
            ? (appFlavor == 'rules'
                ? '${l.pageProbeConsentBody}\n\n${l.pageRulesProbeNotice}'
                : l.pageProbeConsentBody)
            : clear
                ? l.pageProbeClear
                : (appFlavor == 'rules'
                    ? l.pageRulesProbeNotice
                    : l.pageProbeRevokeMessage),
        confirmLabel: grant
            ? l.pageProbeAgree
            : clear
                ? l.logCenterClear
                : l.pageProbeRevoke,
        cancelLabel: l.commonCancel,
        danger: !grant);
    if (yes && mounted) await _run(command);
  }

  Future<void> _copy(List<ProbeReport> reports) async {
    try {
      final json = jsonEncode({
        'schema': 1,
        'reports': [for (final r in reports) r.data]
      });
      await Clipboard.setData(ClipboardData(text: json));
      if (mounted) {
        showBeeToast(context, l.logCenterCopied, tone: BeeTone.success);
      }
    } catch (_) {
      if (mounted) {
        showBeeToast(context, l.pageProbeFailed, tone: BeeTone.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _state;
    return Scaffold(
        backgroundColor: BeeCardTheme.of(context).canvas,
        body: Column(children: [
          BeePageHeader(
              title: l.pageProbeTitle,
              leading: const BackButton(),
              actions: [
                BeeIconButton(
                    label: l.pageProbeRefresh,
                    icon: const BeeLineIcon('RefreshCw', size: 19),
                    onPressed: _busy ? null : _refresh),
              ]),
          Expanded(
              child: BeePageBody(eager: true, children: [
            if (_failed)
              BeeSurface(
                  child: BeeStatus(
                      label: l.pageProbeUnavailable,
                      tone: BeeTone.error,
                      action: TextButton(
                          onPressed: _refresh, child: Text(l.helpCenterRetry))))
            else if (snapshot == null)
              BeeSurface(
                  child:
                      BeeStatus(label: l.pageProbeRefresh, tone: BeeTone.busy))
            else ...[
              _service(snapshot),
              if (snapshot.ready && snapshot.sdk >= 24)
                _card(l.pageProbeTile, 'Grid2x2', [
                  _hint(appFlavor == 'rules'
                      ? l.pageRulesTileHint
                      : l.pageProbeTileHelp),
                  if (snapshot.sdk >= 33)
                    _button(l.pageProbeTileAdd, 'addTile',
                        kind: BeeButtonKind.secondary),
                ]),
              if (snapshot.ready || snapshot.remainingMs > 0) _timer(snapshot),
              ..._history(snapshot.reports),
              if (snapshot.consented)
                TextButton(
                    onPressed: _busy ? null : () => _confirm('revokeConsent'),
                    child: Text(l.pageProbeRevoke)),
            ],
          ])),
        ]));
  }

  Widget _card(String title, String icon, List<Widget> children) => BeeSurface(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          BeeLineIcon(icon, size: 20),
          const SizedBox(width: 10),
          Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)))
        ]),
        for (final child in children) ...[const SizedBox(height: 10), child],
      ]));

  Widget _hint(String text) => Text(text,
      style: TextStyle(
          fontSize: 13,
          height: 1.55,
          color: Theme.of(context).colorScheme.onSurfaceVariant));

  Widget _button(String label, String command,
          {BeeButtonKind kind = BeeButtonKind.primary,
          Map<String, Object>? args}) =>
      BeeButton(
          label: label,
          key: ValueKey('probe-$command'),
          kind: kind,
          onPressed: _busy ? null : () => _run(command, args));

  Widget _service(ProbeSnapshot s) => _card(
          s.ready
              ? l.pageProbeReady
              : s.consented && s.enabled
                  ? l.pageProbeDisconnected
                  : l.pageProbeDisabled,
          s.ready ? 'CircleCheck' : 'ShieldCheck',
          [
            _hint(l.pageProbeInfo),
            if (!s.consented)
              BeeButton(
                  label: l.pageProbeEnable,
                  key: const ValueKey('probe-enable'),
                  onPressed: _busy ? null : () => _confirm('grantConsent'))
            else if (!s.ready) ...[
              _hint(appFlavor == 'rules'
                  ? l.pageRulesPermissionHint
                  : l.pageProbeSettings),
              _button(l.commonGoSettings, 'openSettings'),
            ],
          ]);

  Widget _timer(ProbeSnapshot s) => _card(l.pageProbeTimer, 'Clock', [
        if (s.remainingMs > 0) ...[
          Text(l.pageProbeCountdown((s.remainingMs / 1000).ceil()),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          _button(l.commonCancel, 'cancel', kind: BeeButtonKind.secondary),
        ] else ...[
          _hint(l.pageProbeTimerHelp),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final seconds in [5, 10, 20, 30])
              BeeChoiceChip(
                  label: l.pageProbeSeconds(seconds),
                  selected: seconds == _seconds,
                  compact: true,
                  onSelected:
                      _busy ? null : (_) => setState(() => _seconds = seconds)),
          ]),
          _button(l.pageProbeStart, 'arm', args: {'seconds': _seconds}),
        ],
      ]);

  List<Widget> _history(List<ProbeReport> reports) => [
        _card(l.pageProbeHistory, 'History', [
          _hint(reports.isEmpty ? l.pageProbeEmpty : l.pageProbeHistoryHelp),
          if (reports.isNotEmpty)
            Wrap(spacing: 6, runSpacing: 4, children: [
              BeeButton(
                  label: l.pageProbeCopyAll,
                  kind: BeeButtonKind.secondary,
                  icon: const BeeLineIcon('Copy', size: 17),
                  onPressed: _busy ? null : () => _copy(reports)),
              TextButton(
                  onPressed: _busy ? null : () => _confirm('clear'),
                  child: Text(l.logCenterClear)),
            ]),
        ]),
        for (final report in reports)
          _ReportCard(
              key: ValueKey(report.capturedAt),
              report: report,
              onCopy: _busy ? null : () => _copy([report]),
              onLabel: _busy
                  ? null
                  : (page) => _run('label',
                      {'capturedAt': report.capturedAt, 'actualPage': page})),
      ];
}

class _ReportCard extends StatelessWidget {
  const _ReportCard(
      {required super.key,
      required this.report,
      required this.onCopy,
      required this.onLabel});
  final ProbeReport report;
  final VoidCallback? onCopy;
  final ValueChanged<String>? onLabel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final data = report.data;
    final app = switch (data['app']) {
      'wechat' => l.importBillTypeWechat,
      'alipay' => l.importBillTypeAlipay,
      _ => l.pageProbeUnknown,
    };
    final trigger =
        data['trigger'] == 'tile' ? l.pageProbeTile : l.pageProbeTimer;
    final date = DateFormat('MM-dd HH:mm:ss')
        .format(DateTime.fromMillisecondsSinceEpoch(report.capturedAt));
    final readable = data['readable'] as int;
    final summary = switch (data['status']) {
      'timeout' => l.pageProbeTimedOut,
      'unsupported' => l.pageProbeUnsupported,
      'locked' => l.pageProbeLocked,
      'blocked' => l.pageProbeBlocked,
      'disconnected' => l.pageProbeDisconnected,
      'ok' => readable > 0
          ? l.pageProbeReadable(readable, data['total'] as int)
          : l.pageProbeUnreadable,
      _ => l.pageProbeFailed,
    };
    final ok = data['status'] == 'ok';
    String pageName(Object? page) => switch (page) {
          'success' => l.pageProbeSuccessPage,
          'detail' => l.pageProbeDetailPage,
          'other' => l.commonOther,
          _ => l.pageProbeUnknown,
        };
    final pages = {
      for (final page in ProbeReport.pageLabels)
        page: page == 'unknown' ? l.pageProbeUnlabeled : pageName(page)
    };
    final title = [
      app,
      if (report.actualPage != 'unknown') pages[report.actualPage]!,
      date
    ].join(' · ');
    final theme = Theme.of(context);
    final hint = TextStyle(
        fontSize: 12, height: 1.5, color: theme.colorScheme.onSurfaceVariant);
    return BeeSurface(
        padding: EdgeInsets.zero,
        child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            textColor: theme.colorScheme.onSurface,
            iconColor: theme.colorScheme.onSurface,
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            title: Text(title,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            subtitle: Text(summary, style: hint),
            children: [
              Text(
                  [
                    trigger,
                    'API ${data['sdk']}',
                    if (data['version'] != null) 'v${data['version']}'
                  ].join(' · '),
                  style: hint),
              const SizedBox(height: 12),
              Text(l.pageProbeActual,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final entry in pages.entries)
                  BeeChoiceChip(
                      label: entry.value,
                      compact: true,
                      selected: entry.key == report.actualPage,
                      onSelected:
                          onLabel == null ? null : (_) => onLabel!(entry.key))
              ]),
              if (ok) ...[
                const Divider(height: 24),
                Text('${l.pageProbeGuess} · ${pageName(data['page'])}'),
                Text(
                    [
                      l.pageProbeIdCount(data['withId'] as int),
                      if (data['web'] == true) 'WebView',
                      if (data['merged'] == true) l.pageProbeMerged
                    ].join(' · '),
                    style: hint),
                if (data['truncated'] == true)
                  Text(l.pageProbeTruncated, style: hint),
                const SizedBox(height: 8),
                _Counts(report.counts),
                const SizedBox(height: 8),
                Text(l.pageProbeCandidates, style: hint),
              ],
              const SizedBox(height: 10),
              BeeButton(
                  label: l.pageProbeCopy,
                  icon: const BeeLineIcon('Copy', size: 17),
                  kind: BeeButtonKind.secondary,
                  onPressed: onCopy),
            ]));
  }
}

class _Counts extends StatelessWidget {
  const _Counts(this.counts);
  final Map<String, int> counts;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final labels = {
      'status': l.pageProbePaymentStatus,
      'paid': l.pageProbePaid,
      'amount': l.pageProbeAmount,
      'channel': l.pageProbeChannel,
      'merchant': l.pageProbeMerchant,
      'time': l.pageProbeTime,
      'order': l.pageProbeOrder,
      'maskedOrder': l.pageProbeMaskedOrder,
      'original': l.pageProbeOriginal,
      'discount': l.pageProbeDiscount,
      'balance': l.pageProbeBalance,
    };
    final colors = Theme.of(context).colorScheme;
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final entry in labels.entries)
        DecoratedBox(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: counts[entry.key]! > 0
                    ? colors.primaryContainer
                    : BeeCardTheme.of(context).soft),
            child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Text('${entry.value}  ${counts[entry.key]}',
                    style: TextStyle(
                        fontSize: 12,
                        color: counts[entry.key]! > 0
                            ? colors.onPrimaryContainer
                            : colors.onSurfaceVariant))))
    ]);
  }
}
