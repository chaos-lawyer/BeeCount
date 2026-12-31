import 'dart:convert';
import 'package:flutter/services.dart';

typedef RuleMap = Map<String, dynamic>;
typedef RuleOperation = Future<RuleMap> Function(RuleMap request);

List<RuleMap> ruleRows(Object? value) =>
    value is List ? value.whereType<RuleMap>().toList() : const [];

/// Native state also contains temporary receipt metadata. Never serialize that
/// state back wholesale when updating settings or switching a rule on or off.
class PageRulesSnapshot {
  PageRulesSnapshot(RuleMap data, {required bool includeSample})
      : consented = data['consented'] == true,
        connected = data['connected'] == true,
        notifications = data['notifications'] == true,
        capturing = data['capturing'] == true,
        pickedAt = switch (data['sample']) {
          {'pickedFields': Map _, 'capturedAt': int timestamp} => timestamp,
          _ => null,
        },
        sample = includeSample ? data['sample'] as RuleMap? : null,
        issue = data['issue'] as String? ?? '',
        settings = {
          'enabled': data['enabled'] == true,
          'mode': data['mode'] ?? 'notify',
          'notifySuccess': data['notifySuccess'] != false,
          'hideOnLock': data['hideOnLock'] != false,
          'rules': ruleRows(data['rules']),
        };

  final bool consented, connected, notifications, capturing;
  // Only keep a timestamp outside the editor. Never cache the receipt in
  // the rules list, or let a later sample replace the one the user tapped.
  static const sampleLifetime = Duration(minutes: 5);
  final int? pickedAt;
  final RuleMap? sample;
  final String issue;
  final RuleMap settings;
  List<RuleMap> get rules => settings['rules'] as List<RuleMap>;
  bool get ready => consented && connected;
}

abstract final class PageRulesChannel {
  static const _channel = MethodChannel('com.tntlikely.beecount/page_rules');

  /// Read only the switch and service connection, never the temporary sample.
  static Future<({bool enabled, bool connected})> status() async {
    final result = await _channel
        .invokeMapMethod<String, bool>('status')
        .timeout(const Duration(seconds: 5));
    if (result case {'enabled': bool enabled, 'connected': bool connected}) {
      return (enabled: enabled, connected: connected);
    }
    throw const FormatException('Invalid page rules status');
  }

  static Future<bool> run(String command, [Object? input]) async =>
      await _channel
          .invokeMethod<bool>(command, input)
          .timeout(const Duration(seconds: 8)) ==
      true;

  static Future<RuleMap> _read(String command, [String? input]) async {
    final raw = await _channel
        .invokeMethod<String>(command, input)
        .timeout(const Duration(seconds: 5));
    return jsonDecode(raw!) as RuleMap;
  }

  static Future<PageRulesSnapshot> state({bool includeSample = false}) async =>
      PageRulesSnapshot(await _read('state'), includeSample: includeSample);

  static Future<RuleMap> preview(RuleMap rule) =>
      _read('preview', jsonEncode(rule));
  static Future<bool> save(RuleMap settings) =>
      run('save', jsonEncode(settings));
}
