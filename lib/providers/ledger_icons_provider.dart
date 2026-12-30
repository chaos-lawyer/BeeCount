import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/db.dart';
import '../services/system/logger_service.dart';
import '../utils/account_icon_value.dart';
import 'database_providers.dart' show ledgersStreamProvider;
import 'sync_providers.dart' show activeCloudRuntimeProvider;

// A newly seeded book may not have a sync ID yet. This prefix is forbidden
// in external IDs and never leaves this device. Keep legacy short IDs intact.
const _local = '\u0000local:';
String ledgerIconKey(int id, String? syncId) =>
    syncId == null || syncId.isEmpty ? '$_local$id' : syncId;

typedef LedgerIconMap = Map<String, String?>;

class LedgerIconSession {
  const LedgerIconSession(this.key, this.patch);
  final String key;
  final Future<Map<String, dynamic>?> Function(LedgerIconMap changes) patch;
}

typedef LedgerProfile = ({
  String key,
  String uid,
  BeeCountCloudProvider cloud,
  BeeCountCloudAuthService auth,
});

final ledgerProfileProvider = Provider<LedgerProfile?>((ref) {
  final runtime = ref.watch(activeCloudRuntimeProvider).asData?.value;
  final cloud = runtime?.provider;
  if (runtime == null || cloud is! BeeCountCloudProvider) return null;
  final auth = cloud.auth;
  if (auth is! BeeCountCloudAuthService) return null;
  final uid = auth.currentUserId;
  final sub = auth.authStateChanges.listen((_) {
    if (uid != auth.currentUserId) ref.invalidateSelf();
  });
  ref.onDispose(sub.cancel);
  if (uid == null) return null;
  final key =
      sha256.convert(utf8.encode('${runtime.identity}:$uid')).toString();
  return (key: key, uid: uid, cloud: cloud, auth: auth);
});

final ledgerIconSessionProvider = Provider<LedgerIconSession?>((ref) {
  final profile = ref.watch(ledgerProfileProvider);
  if (profile == null) return null;
  final (:key, :uid, :cloud, :auth) = profile;
  return LedgerIconSession(key, (changes) async {
    if (auth.currentUserId != uid) throw StateError('Account changed');
    final updated = await cloud.updateMyProfileLedgerIcons(
      changes,
      expectedUserId: uid,
    );
    if (updated.userId != uid || auth.currentUserId != uid) {
      throw StateError('Account changed');
    }
    return updated.appearance;
  });
});

final ledgerIconsProvider =
    AsyncNotifierProvider<LedgerIconsNotifier, LedgerIconMap>(
        LedgerIconsNotifier.new);

final ledgerIconBySyncIdProvider = Provider.autoDispose.family<String?, String>(
    (ref, id) => ref
        .watch(ledgerIconsProvider.select((state) => state.asData?.value[id])));
final ledgerIconProvider = Provider.autoDispose.family<String?, Ledger>(
  (ref, ledger) => ref.watch(
      ledgerIconBySyncIdProvider(ledgerIconKey(ledger.id, ledger.syncId))),
);

LedgerIconMap _readIcons(Object? data, {bool local = false}) {
  final icons = <String, String?>{};
  if (data is! Map) return icons;
  for (final entry in data.entries) {
    final id = entry.key;
    final icon = entry.value;
    if (id is! String || id.isEmpty || (!local && id.startsWith(_local))) {
      continue;
    }
    if (icon == null || icon is String && AccountIconValue.isValid(icon)) {
      icons[id] = icon as String?;
    }
  }
  return icons;
}

/// Acknowledged snapshot and outbox share one durable record. Keep them
/// separate so a delayed PATCH cannot revert a newer Web edit or hide a
/// subsequent local edit. A null *value* is a reset, not a missing key.
class LedgerIconsNotifier extends AsyncNotifier<LedgerIconMap> {
  LedgerIconSession? _session;
  int _generation = 0;
  int? _pushing;
  int _version = 0;
  LedgerIconMap _icons = const {};
  LedgerIconMap _pending = const {};
  Future<void> _writes = Future.value();
  bool _unsupported = false;

  String get _key => 'ledger_icons.v1.${_session?.key ?? "local"}';
  LedgerIconMap get _visible => Map.unmodifiable({..._icons, ..._pending});

  @override
  Future<LedgerIconMap> build() async {
    _session = ref.watch(ledgerIconSessionProvider);
    final generation = ++_generation;
    ref.onDispose(() => _generation++);
    _unsupported = false;
    _version = 0;
    _icons = _pending = const {};
    final key = _key;
    await _writes;
    final prefs = await SharedPreferences.getInstance();
    if (generation != _generation) return const {};
    final stored = prefs.getString(key);
    if (stored != null) {
      try {
        final data = jsonDecode(stored);
        if (data is Map && data['version'] is int) {
          _version = data['version'] as int;
          _icons = _readIcons(data['icons'], local: true);
          _pending = _readIcons(data['pending']);
        }
      } on FormatException {
        logger.warning('profile_sync', 'Invalid cached ledger icons');
      }
    }
    return _visible;
  }

  Future<void> _enqueue(int generation, Future<void> Function() action) {
    final next = _writes.then((_) async {
      if (generation != _generation) throw StateError('Account changed');
      await action();
    });
    _writes = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<void> _store(
      int version, LedgerIconMap icons, LedgerIconMap pending) async {
    if (version == _version &&
        mapEquals(icons, _icons) &&
        mapEquals(pending, _pending)) {
      return;
    }
    final generation = _generation;
    final key = _key;
    final prefs = await SharedPreferences.getInstance();
    final text = jsonEncode({
      'version': version,
      'icons': icons,
      'pending': pending,
    });
    try {
      if (!await prefs.setString(key, text)) {
        throw StateError('Could not save ledger icons');
      }
    } catch (_) {
      await prefs.reload();
      rethrow;
    }
    if (generation != _generation) return;
    _version = version;
    _icons = icons;
    _pending = pending;
    state = AsyncData(_visible);
  }

  Future<void> save(Ledger ledger, String? icon,
      {required String? expectedProfile}) async {
    if (icon != null && !AccountIconValue.isValid(icon)) {
      throw const FormatException('Invalid ledger icon');
    }
    final generation = _generation;
    await future;
    await _enqueue(generation, () async {
      if (_session?.key != expectedProfile) throw StateError('Account changed');
      final id = ledgerIconKey(ledger.id, ledger.syncId);
      if (_session == null || id.startsWith(_local)) {
        await _store(_version, {..._icons, id: icon}, _pending);
      } else {
        await _store(_version, _icons, {..._pending, id: icon});
      }
    });
    if (generation == _generation) unawaited(_flush());
  }

  Future<void> applyCloudAppearance(
      BeeCountCloudProvider cloud, Map<String, dynamic> appearance) async {
    try {
      final generation = _generation;
      await future;
      if (generation != _generation || _session == null) return;
      final unbound = _icons.keys.any((id) => id.startsWith(_local));
      final ledgers = unbound
          ? await ref.read(ledgersStreamProvider.future)
          : const <Ledger>[];
      if (generation != _generation ||
          !identical(
              ref.read(activeCloudRuntimeProvider).asData?.value?.provider,
              cloud)) {
        return;
      }
      await receive(appearance, ledgers: ledgers);
    } catch (_) {
      logger.warning('profile_sync', 'Could not apply ledger icons');
    }
  }

  /// Every profile pull, including startup and reconnect, retries offline edits.
  Future<void> receive(Map<String, dynamic> appearance,
      {List<Ledger> ledgers = const []}) async {
    final generation = _generation;
    await future;
    if (_session == null) return;
    await _enqueue(generation, () async {
      final revision = appearance['ledger_icons_version'];
      final hasIcons = revision is int && appearance['ledger_icons'] is Map;
      if (hasIcons) _unsupported = false;
      final newer = hasIcons && revision > _version;
      final icons = newer ? _snapshot(appearance) : {..._icons};
      final pending = {..._pending};
      for (final ledger in ledgers) {
        final id = ledger.syncId;
        final local = ledgerIconKey(ledger.id, null);
        if (id == null || id.isEmpty || !icons.containsKey(local)) continue;
        final icon = icons.remove(local);
        if (!icons.containsKey(id)) pending.putIfAbsent(id, () => icon);
      }
      await _store(newer ? revision : _version, icons, pending);
    });
    if (generation == _generation && !_unsupported) await _flush();
  }

  LedgerIconMap _snapshot(Map<String, dynamic> appearance) => {
        ..._readIcons(appearance['ledger_icons']),
        for (final entry in _icons.entries)
          if (entry.key.startsWith(_local)) entry.key: entry.value,
      };

  Future<void> _flush() async {
    final generation = _generation;
    final session = _session;
    if (session == null || _pushing == generation || _pending.isEmpty) return;
    _pushing = generation;
    try {
      while (generation == _generation && _pending.isNotEmpty) {
        final sent =
            Map<String, String?>.fromEntries(_pending.entries.take(256));
        final ack = await session.patch(sent);
        if (generation != _generation) return;
        final revision = ack?['ledger_icons_version'];
        if (ack == null || revision is! int || ack['ledger_icons'] is! Map) {
          // Do not enter an echo loop against old servers that ignore our PATCH.
          _unsupported = true;
          return;
        }
        final accepted = _snapshot(ack);
        if (sent.keys.any(
            (id) => !accepted.containsKey(id) || accepted[id] != sent[id])) {
          throw StateError('Server did not confirm ledger icons');
        }
        await _enqueue(generation, () async {
          final pending = {..._pending};
          for (final id in sent.keys) {
            if (pending[id] == sent[id]) pending.remove(id);
          }
          await _store(
            revision >= _version ? revision : _version,
            revision >= _version ? _snapshot(ack) : _icons,
            pending,
          );
        });
      }
    } catch (_) {
      logger.warning('profile_sync', 'Ledger icons pending upload');
    } finally {
      if (_pushing == generation) _pushing = null;
    }
  }
}
