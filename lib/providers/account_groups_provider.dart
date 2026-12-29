import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/system/logger_service.dart';
import 'sync_providers.dart'
    show activeCloudRuntimeProvider, loadPersistedCloudCapabilities;

const _keepIcon = Object();

class CustomAccountGroup {
  const CustomAccountGroup({
    required this.id,
    required this.name,
    this.icon,
    this.accountIds = const [],
  });

  final String id, name;
  final String? icon;
  final List<String> accountIds;

  factory CustomAccountGroup.fromJson(Map<String, dynamic> json) =>
      CustomAccountGroup(
        id: json['id'] as String,
        name: json['name'] as String,
        icon: json['icon'] as String?,
        accountIds: List<String>.unmodifiable(json['account_ids'] as List),
      );

  CustomAccountGroup copyWith(
          {String? id,
          String? name,
          Object? icon = _keepIcon,
          List<String>? accountIds}) =>
      CustomAccountGroup(
        id: id ?? this.id,
        name: name ?? this.name,
        icon: identical(icon, _keepIcon) ? this.icon : icon as String?,
        accountIds: accountIds ?? this.accountIds,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'account_ids': accountIds,
      };
}

class AccountGroupLayout {
  const AccountGroupLayout({
    this.version = 0,
    this.groups = const [],
    this.defaultIcons = const {},
    this.groupOrder = const [],
    this.accountOrder = const [],
    this.removedDefaults = const [],
  });

  final int version;
  final List<CustomAccountGroup> groups;
  final Map<String, String> defaultIcons;
  // Keep order separate from membership. A hidden or not-yet-synced account
  // can retain its position even when another device reorders visible rows.
  final List<String> groupOrder;
  final List<String> accountOrder;
  final List<String> removedDefaults;

  String? customGroupId(String? accountId) {
    if (accountId == null) return null;
    for (final group in groups) {
      if (group.accountIds.contains(accountId)) return group.id;
    }
    return null;
  }

  factory AccountGroupLayout.fromJson(Map<String, dynamic> json) =>
      AccountGroupLayout(
        version: json['version'] as int,
        groups: List.unmodifiable((json['groups'] as List).map((group) =>
            CustomAccountGroup.fromJson(group as Map<String, dynamic>))),
        defaultIcons: Map<String, String>.unmodifiable(
            json['default_icons'] as Map? ?? const {}),
        groupOrder:
            List<String>.unmodifiable(json['group_order'] as List? ?? const []),
        accountOrder: List<String>.unmodifiable(
            json['account_order'] as List? ?? const []),
        removedDefaults: List<String>.unmodifiable(
            json['removed_defaults'] as List? ?? const []),
      );

  AccountGroupLayout copyWith(
          {int? version,
          List<CustomAccountGroup>? groups,
          Map<String, String>? defaultIcons,
          List<String>? groupOrder,
          List<String>? accountOrder,
          List<String>? removedDefaults}) =>
      AccountGroupLayout(
        version: version ?? this.version,
        groups: groups ?? this.groups,
        defaultIcons: defaultIcons ?? this.defaultIcons,
        groupOrder: groupOrder ?? this.groupOrder,
        accountOrder: accountOrder ?? this.accountOrder,
        removedDefaults: removedDefaults ?? this.removedDefaults,
      );

  Map<String, dynamic> toJson() => {
        'version': version,
        'groups': groups.map((g) => g.toJson()).toList(),
        'default_icons': defaultIcons,
        'group_order': groupOrder,
        'account_order': accountOrder,
        'removed_defaults': removedDefaults,
      };

  // Older servers reject unknown fields. Never strip an actual layout edit,
  // or omit an explicit reset on a server that understands sorting.
  Map<String, dynamic> toProfileJson(Set<String> capabilities) {
    final data = toJson();
    if (capabilities.contains('account_groups_v1') &&
        !capabilities.contains('asset_group_order_v1') &&
        groupOrder.isEmpty &&
        accountOrder.isEmpty &&
        removedDefaults.isEmpty) {
      data.remove('group_order');
      data.remove('account_order');
      data.remove('removed_defaults');
    }
    return data;
  }

  bool sameContent(AccountGroupLayout other) =>
      mapEquals(defaultIcons, other.defaultIcons) &&
      listEquals(groupOrder, other.groupOrder) &&
      listEquals(accountOrder, other.accountOrder) &&
      listEquals(removedDefaults, other.removedDefaults) &&
      groups.length == other.groups.length &&
      groups.asMap().entries.every((entry) {
        final a = entry.value, b = other.groups[entry.key];
        return a.id == b.id &&
            a.name == b.name &&
            a.icon == b.icon &&
            listEquals(a.accountIds, b.accountIds);
      });
}

/// A form edits one membership, never the layout snapshot it opened with.
/// A null target removes the override and restores type-based grouping.
class AccountGroupChoice {
  const AccountGroupChoice({
    required this.profile,
    required this.original,
    required this.target,
  });

  final String? profile, original, target;

  bool isValid(
      AccountGroupLayout layout, String? currentProfile, String? accountId) {
    if (currentProfile != profile ||
        (target != null && !layout.groups.any((g) => g.id == target))) {
      return false;
    }
    final actual = layout.customGroupId(accountId);
    return actual == original || actual == target;
  }
}

/// All profile reads and writes are scoped to the signed-in user and server.
/// An offline edit is durable before any network request is made.
class AccountGroupSession {
  const AccountGroupSession(this.key, this.write, this.read);
  final String key;
  final Future<AccountGroupLayout> Function(AccountGroupLayout) write;
  final Future<AccountGroupLayout?> Function() read;
}

const _field = 'account_groups';

AccountGroupLayout? _fromProfile(Map<String, dynamic>? appearance) {
  final data = appearance?[_field];
  return data == null
      ? null
      : AccountGroupLayout.fromJson(data as Map<String, dynamic>);
}

final accountGroupSessionProvider = Provider<AccountGroupSession?>((ref) {
  final runtime = ref.watch(activeCloudRuntimeProvider).valueOrNull;
  final cloud = runtime?.provider;
  if (runtime == null || cloud is! BeeCountCloudProvider) return null;
  final auth = cloud.auth;
  if (auth is! BeeCountCloudAuthService) return null;
  final uid = auth.currentUserId;
  final sub = auth.authStateChanges.listen((_) {
    if (auth.currentUserId != uid) ref.invalidateSelf();
  });
  ref.onDispose(sub.cancel);
  if (uid == null) return null;
  final key =
      sha256.convert(utf8.encode('${runtime.identity}:$uid')).toString();
  return AccountGroupSession(key, (layout) async {
    final capabilities = await loadPersistedCloudCapabilities(cloud);
    if (auth.currentUserId != uid) throw StateError('Account changed');
    final updated = await cloud
        .updateMyProfileAccountGroups(layout.toProfileJson(capabilities));
    final remote = _fromProfile(updated.appearance);
    if (updated.userId != uid ||
        auth.currentUserId != uid ||
        remote == null ||
        remote.version != layout.version + 1 ||
        !remote.sameContent(layout)) {
      throw StateError('Server did not confirm account groups');
    }
    return remote;
  }, () async {
    if (auth.currentUserId != uid) throw StateError('Account changed');
    final profile = await cloud.getMyProfile();
    if (profile.userId != uid || auth.currentUserId != uid) return null;
    return _fromProfile(profile.appearance);
  });
});

final accountGroupsProvider =
    AsyncNotifierProvider<AccountGroupsNotifier, AccountGroupLayout>(
        AccountGroupsNotifier.new);

final accountGroupsPendingProvider = Provider<bool>((ref) {
  ref.watch(accountGroupsProvider);
  return ref.watch(accountGroupsProvider.notifier)._pending;
});
final accountGroupsConflictProvider = Provider<bool>((ref) {
  ref.watch(accountGroupsProvider);
  return ref.watch(accountGroupsProvider.notifier)._conflict != null;
});

// A pending upload can advance the version without changing group content.
// Reuse that version, but never overwrite another edit or a different profile.
AccountGroupLayout? latestAccountGroupLayout(
    WidgetRef ref, AccountGroupLayout original, String? profile) {
  final current = ref.read(accountGroupsProvider).asData?.value;
  if (ref.read(accountGroupsConflictProvider) ||
      profile != ref.read(accountGroupSessionProvider)?.key ||
      current == null ||
      !current.sameContent(original)) {
    return null;
  }
  return current;
}

class AccountGroupsNotifier extends AsyncNotifier<AccountGroupLayout> {
  AccountGroupSession? _session;
  AccountGroupLayout? _conflict;
  bool _pending = false;
  int _generation = 0;
  int? _pushing;
  Future<void> _writes = Future.value();

  String get _key => 'account_groups.v1.${_session?.key ?? "local"}';

  @override
  Future<AccountGroupLayout> build() async {
    _session = ref.watch(accountGroupSessionProvider);
    final current = ++_generation;
    ref.onDispose(() => _generation++);
    _pending = false;
    _conflict = null;
    final key = _key;
    await _writes;
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(key);
    if (current != _generation || text == null) {
      return const AccountGroupLayout();
    }
    final data = jsonDecode(text) as Map<String, dynamic>;
    _pending = data['pending'] == true;
    if (data['conflict'] != null) {
      _conflict =
          AccountGroupLayout.fromJson(data['conflict'] as Map<String, dynamic>);
    }
    return AccountGroupLayout.fromJson(data);
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final current = _generation;
    final next = _writes.then((_) async {
      if (current == _generation) await operation();
    });
    _writes = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<void> _store(AccountGroupLayout layout,
      {bool pending = false, AccountGroupLayout? conflict}) async {
    final current = _generation;
    final key = _key;
    final text = jsonEncode({
      ...layout.toJson(),
      'pending': pending,
      if (conflict != null) 'conflict': conflict.toJson()
    });
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(key, text)) {
      await prefs.reload();
      throw StateError('Could not save account groups');
    }
    if (current != _generation) return;
    _pending = pending;
    _conflict = conflict;
    state = AsyncData(layout.copyWith());
  }

  Future<void> save(AccountGroupLayout layout) async {
    await future;
    await _enqueue(() async {
      if (_conflict != null || state.requireValue.version != layout.version) {
        throw StateError('Account groups changed');
      }
      await _store(layout, pending: _session != null);
    });
    unawaited(_push());
  }

  /// Recheck inside the write queue. A sync or reorder may have finished
  /// between the user picking a group and the new account getting a sync ID.
  Future<bool> assignAccount(
      String accountId, AccountGroupChoice choice) async {
    if (accountId.isEmpty) return false;
    await future;
    var applied = false;
    await _enqueue(() async {
      final layout = state.requireValue;
      if (_conflict != null ||
          !choice.isValid(layout, _session?.key, accountId)) {
        return;
      }
      if (layout.customGroupId(accountId) != choice.target) {
        final groups = [
          for (final group in layout.groups)
            if (group.id == choice.target)
              group.copyWith(accountIds: [...group.accountIds, accountId])
            else if (group.accountIds.contains(accountId))
              group.copyWith(
                  accountIds: [...group.accountIds]..remove(accountId))
            else
              group,
        ];
        await _store(layout.copyWith(groups: groups),
            pending: _session != null);
      }
      applied = true;
    });
    if (applied) unawaited(_push());
    return applied;
  }

  Future<void> resolveConflict({required bool useLocal}) async {
    await _enqueue(() async {
      final remote = _conflict;
      if (remote == null) return;
      await _store(
          useLocal
              ? state.requireValue.copyWith(version: remote.version)
              : remote,
          pending: useLocal);
    });
    if (useLocal) unawaited(_push());
  }

  Future<void> applyCloudAppearance(
      BeeCountCloudProvider cloud, Map<String, dynamic> appearance) async {
    try {
      final session = _session;
      await future;
      if (session == null ||
          !identical(session, _session) ||
          !identical(ref.read(activeCloudRuntimeProvider).valueOrNull?.provider,
              cloud)) {
        return;
      }
      await receive(_fromProfile(appearance));
    } catch (_) {
      logger.warning('profile_sync', 'Could not apply account groups');
    }
  }

  /// Incoming profile events and edit responses can race. Never replace a
  /// pending offline edit or move the last acknowledged version backwards.
  Future<void> receive(AccountGroupLayout? remote) async {
    await future;
    if (_session == null) return;
    await _enqueue(() async {
      if (remote == null) return;
      final local = state.requireValue;
      if (remote.version <= (_conflict?.version ?? local.version)) return;
      if (!_pending || local.sameContent(remote)) {
        await _store(remote);
      } else {
        await _store(local, pending: true, conflict: remote);
      }
    });
    await _push();
  }

  Future<void> _push() async {
    final session = _session;
    final generation = _generation;
    if (session == null ||
        _pushing == generation ||
        !_pending ||
        _conflict != null) {
      return;
    }
    _pushing = generation;
    try {
      while (generation == _generation && _pending && _conflict == null) {
        final sent = state.requireValue;
        final ack = await session.write(sent);
        if (generation != _generation) return;
        await _enqueue(() async {
          final local = state.requireValue;
          if ((_conflict?.version ?? local.version) > ack.version ||
              !_pending) {
            return;
          }
          // A subsequent edit made while uploading starts from our own new version.
          await _store(local.copyWith(version: ack.version),
              pending: !local.sameContent(sent));
        });
      }
    } catch (_) {
      // A lost acknowledgement and a real write conflict are distinguishable
      // by the remote version and content. A failed read leaves the edit queued.
      try {
        if (generation != _generation) return;
        final remote = await session.read();
        if (generation == _generation && remote != null) await receive(remote);
      } catch (_) {
        logger.warning('profile_sync', 'Account groups pending upload');
      }
    } finally {
      if (_pushing == generation) _pushing = null;
    }
  }
}
