import 'dart:async';
import 'dart:convert';

import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/db.dart';
import '../services/system/logger_service.dart';
import 'database_providers.dart';
import 'ledger_icons_provider.dart';

/// Personal startup preference, independent of the live editor/active ledger.
/// Never send a SQLite row ID as a Cloud ledger ID.
String defaultLedgerKey(int id, String? syncId) => ledgerIconKey(id, syncId);

bool matchesDefaultLedger(String? key, int id, String? syncId) =>
    key != null && (key == syncId || key == defaultLedgerKey(id, null));

int? startupLedgerId(List<Ledger> ledgers, String? preferred, int? last) {
  final match =
      ledgers.where((l) => matchesDefaultLedger(preferred, l.id, l.syncId));
  return match.firstOrNull?.id ??
      ledgers.where((l) => l.id == last).firstOrNull?.id ??
      ledgers.firstOrNull?.id;
}

typedef DefaultLedgerSession = ({
  String key,
  Future<Map<String, dynamic>?> Function(String?) patch,
});

final defaultLedgerSessionProvider = Provider<DefaultLedgerSession?>((ref) {
  final profile = ref.watch(ledgerProfileProvider);
  if (profile == null) return null;
  final (:key, :uid, :cloud, :auth) = profile;
  return (
    key: key,
    patch: (String? id) async {
      if (auth.currentUserId != uid) throw StateError('Account changed');
      final ack =
          await cloud.updateMyProfileDefaultLedger(id, expectedUserId: uid);
      if (ack.userId != uid || auth.currentUserId != uid) {
        throw StateError('Account changed');
      }
      return ack.appearance;
    }
  );
});

final defaultLedgerProvider =
    AsyncNotifierProvider<DefaultLedgerPreference, String?>(
        DefaultLedgerPreference.new);

/// Keep the pending edit (including an explicit reset) and latest remote
/// revision together. A delayed response must not erase a newer edit.
class DefaultLedgerPreference extends AsyncNotifier<String?> {
  DefaultLedgerSession? _session;
  int _generation = 0, _version = 0;
  int? _uploading;
  String? _remote, _value;
  bool _pending = false, _unsupported = false;
  Future<void> _writes = Future.value();

  String get _key => 'default_ledger.v1.${_session?.key ?? "local"}';
  bool get _unbound => _value?.startsWith('\u0000') == true;

  @override
  Future<String?> build() async {
    _session = ref.watch(defaultLedgerSessionProvider);
    final generation = ++_generation;
    ref.onDispose(() => _generation++);
    _version = 0;
    _value = _remote = null;
    _pending = _unsupported = false;
    await _writes;
    final prefs = await SharedPreferences.getInstance();
    if (generation != _generation) return null;
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        final data = jsonDecode(raw);
        if (data is Map &&
            data['version'] is int &&
            data['remote'] is String? &&
            data['value'] is String?) {
          _version = data['version'];
          _remote = data['remote'];
          _value = data['value'];
          _pending = data['pending'] == true;
        }
      } on FormatException {
        logger.warning('profile_sync', 'Invalid cached default ledger');
      }
    }
    return _value;
  }

  Future<void> _enqueue(int generation, Future<void> Function() action) {
    final next = _writes.then((_) async {
      if (generation != _generation) throw StateError('Account changed');
      await action();
    });
    _writes = next.catchError((Object _) {});
    return next;
  }

  Future<void> _store(
      String? value, bool pending, int version, String? remote) async {
    if (_value == value &&
        _pending == pending &&
        _version == version &&
        _remote == remote) {
      return;
    }
    final key = _key;
    final generation = _generation;
    final prefs = await SharedPreferences.getInstance();
    final data = jsonEncode({
      'value': value,
      'pending': pending,
      'version': version,
      'remote': remote
    });
    try {
      if (!await prefs.setString(key, data)) {
        throw StateError('Could not save default ledger');
      }
    } catch (_) {
      await prefs.reload();
      rethrow;
    }
    if (generation != _generation) return;
    _value = value;
    _pending = pending;
    _version = version;
    _remote = remote;
    state = AsyncData(value);
  }

  Future<void> save(String? key, {required String? expectedProfile}) async {
    final generation = _generation;
    await future;
    await _enqueue(generation, () {
      if (_session?.key != expectedProfile) throw StateError('Account changed');
      return _store(key, _session != null, _version, _remote);
    });
    if (generation == _generation) unawaited(_flush());
  }

  Future<void> applyCloudAppearance(
      BeeCountCloudProvider cloud, Map<String, dynamic> appearance) async {
    try {
      final profile = ref.read(ledgerProfileProvider);
      if (profile == null || !identical(profile.cloud, cloud)) return;
      await future;
      if (profile != ref.read(ledgerProfileProvider)) return;
      final ledgers = _unbound
          ? await ref.read(ledgersStreamProvider.future)
          : const <Ledger>[];
      if (profile != ref.read(ledgerProfileProvider)) return;
      await receive(appearance, ledgers: ledgers);
    } catch (_) {
      logger.warning('profile_sync', 'Could not apply default ledger');
    }
  }

  Future<void> receive(Map<String, dynamic> appearance,
      {List<Ledger> ledgers = const []}) async {
    final generation = _generation;
    await future;
    await _enqueue(generation, () async {
      if (_session == null) return;
      final revision = appearance['default_ledger_id_version'];
      final id = appearance['default_ledger_id'];
      if (revision is int &&
          revision > _version &&
          appearance.containsKey('default_ledger_id') &&
          (id == null ||
              id is String && id.isNotEmpty && !id.startsWith('\u0000'))) {
        _unsupported = false;
        await _store(_pending ? _value : id, _pending, revision, id);
      }
      if (generation != _generation || !_unbound) return;
      final row = ledgers
          .where((l) => defaultLedgerKey(l.id, null) == _value)
          .firstOrNull;
      if (row?.syncId?.isNotEmpty == true) {
        await _store(row!.syncId, true, _version, _remote);
      }
    });
    if (generation == _generation && !_unsupported) await _flush();
  }

  Future<void> _flush() async {
    final generation = _generation;
    final session = _session;
    if (session == null || _uploading == generation) return;
    _uploading = generation;
    try {
      while (generation == _generation && _pending && !_unbound) {
        final sent = _value;
        final ack = await session.patch(sent);
        if (generation != _generation) return;
        final revision = ack?['default_ledger_id_version'];
        if (ack == null ||
            revision is! int ||
            !ack.containsKey('default_ledger_id')) {
          _unsupported = true;
          return;
        }
        if (ack['default_ledger_id'] != sent) {
          throw StateError('Unconfirmed default ledger');
        }
        await _enqueue(generation, () {
          final remote = revision >= _version ? sent : _remote;
          final pending = _value != sent;
          return _store(pending ? _value : remote, pending,
              revision >= _version ? revision : _version, remote);
        });
      }
    } catch (_) {
      logger.warning('profile_sync', 'Default ledger pending upload');
    } finally {
      if (_uploading == generation) _uploading = null;
    }
  }
}
