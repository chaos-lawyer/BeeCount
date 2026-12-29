import 'package:flutter/services.dart';

/// Available only in the Android probe flavor. A check always requires an
/// explicit tap, independently of the lifecycle of the Flutter page.
abstract final class PageProbeChannel {
  static const _channel = MethodChannel('com.tntlikely.beecount/page_probe');

  static Future<Object?> invoke(String method, [Map<String, Object>? args]) =>
      _channel
          .invokeMethod<Object>(method, args)
          .timeout(const Duration(seconds: 5));

  static Future<ProbeSnapshot> status() async =>
      ProbeSnapshot(await invoke('status') as Map);
}

class ProbeSnapshot {
  ProbeSnapshot(Map raw)
      : consented = raw['consented'] == true,
        enabled = raw['enabled'] == true,
        connected = raw['connected'] == true,
        sdk = raw['sdk'] as int,
        remainingMs = raw['remainingMs'] as int,
        reports = (raw['reports'] as List)
            .whereType<Map>()
            .take(20)
            .map(ProbeReport.fromMap)
            .toList();

  final bool consented, enabled, connected;
  final int sdk, remainingMs;
  final List<ProbeReport> reports;
  bool get ready => consented && connected && enabled;
}

/// Keep the clipboard contract separate from native storage. Never copy an
/// arbitrary channel payload, even when a newer build adds debugging fields.
class ProbeReport {
  ProbeReport._(this.data);
  final Map<String, Object> data;
  int get capturedAt => data['capturedAt'] as int;
  String get actualPage => data['actualPage'] as String;
  Map<String, int> get counts => data['counts'] as Map<String, int>;

  static const fields = [
    'status',
    'paid',
    'amount',
    'channel',
    'merchant',
    'time',
    'order',
    'maskedOrder',
    'original',
    'discount',
    'balance'
  ];
  static const pageLabels = ['success', 'detail', 'other', 'unknown'];

  factory ProbeReport.fromMap(Map raw) {
    String code(Object? value, List<String> whitelist) =>
        whitelist.contains(value) ? value as String : 'unknown';
    int count(Object? value) => value is int && value >= 0 ? value : 0;
    final version = raw['version'];
    final counts = raw['counts'] as Map? ?? const {};
    final hits = raw['hits'] as List? ?? const [];
    return ProbeReport._({
      'capturedAt': raw['capturedAt'] as int,
      'sdk': count(raw['sdk']),
      if (version is String &&
          RegExp(r'^[0-9]{1,4}(?:[.][0-9]{1,6}){1,5}$').hasMatch(version))
        'version': version,
      'app': code(raw['app'], const ['wechat', 'alipay']),
      'trigger': code(raw['trigger'], const ['timer', 'tile']),
      'status': code(raw['status'], const [
        'ok',
        'timeout',
        'unsupported',
        'locked',
        'disconnected',
        'error',
        'blocked'
      ]),
      'actualPage': code(raw['actualPage'], pageLabels),
      'page': code(raw['page'], const [...pageLabels, 'blocked']),
      for (final k in ['total', 'readable', 'empty', 'withId'])
        k: count(raw[k]),
      for (final k in ['web', 'merged', 'truncated']) k: raw[k] == true,
      'counts': {for (final k in fields) k: count(counts[k])},
      'hits': [
        for (final hit in hits.whereType<Map>().take(48))
          if (fields.contains(hit['field']))
            {
              'field': hit['field'] as String,
              'node': count(hit['node']),
              'parent': hit['parent'] is int ? hit['parent'] as int : -1,
              'source': code(hit['source'], const ['text', 'desc']),
              'id': hit['id'] == true,
              'kind': code(
                  hit['kind'], const ['web', 'text', 'view', 'group', 'other']),
              'via': code(hit['via'], const ['direct', 'merged', 'adjacent']),
            },
      ]
    });
  }
}
