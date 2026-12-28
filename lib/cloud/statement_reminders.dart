import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/sync_providers.dart';
import '../utils/app_localizations_resolver.dart';

const _capability = 'statement_inbox_v1';
final _statementId =
    RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');

/// A notification is never a URL. Keep the configured origin and deployment
/// path, and let the browser use its own login, even on a cold launch.
Uri? statementReviewUri(String baseUrl, [String? id]) {
  final base = Uri.tryParse(baseUrl);
  if (base == null ||
      !const {'https', 'http'}.contains(base.scheme) ||
      base.host.isEmpty ||
      base.userInfo.isNotEmpty ||
      base.hasFragment ||
      base.hasQuery ||
      baseUrl.contains(r'\') ||
      (id != null && !_statementId.hasMatch(id))) {
    return null;
  }
  return base.replace(
    pathSegments: [
      ...base.pathSegments.where((s) => s.isNotEmpty),
      'app',
      'reconciliation'
    ],
    queryParameters: id == null ? null : {'statement': id},
  );
}

final statementRemindersProvider =
    StateNotifierProvider<StatementReminders, int?>((ref) {
  final reminders = StatementReminders();
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return reminders;
  }
  reminders.listenForTaps();
  ref.listen(beecountCloudProviderInstance, (_, result) {
    if (result is AsyncData<BeeCountCloudProvider?>) {
      reminders.bind(result.value);
    }
  }, fireImmediately: true);
  ref.listen(beecountCloudServerInfoProvider, (_, info) {
    if (info is AsyncData<BeeCountCloudServerVersion?> && info.value != null) {
      reminders.setSupported(info.value!.capabilities.contains(_capability));
    }
  }, fireImmediately: true);
  return reminders;
});

/// The native worker and foreground share a single set of notification IDs.
/// Null hides the shortcut on unsupported servers and after sign-out.
class StatementReminders extends StateNotifier<int?> {
  StatementReminders({
    MethodChannel? channel,
    Future<bool> Function(Uri)? open,
  })  : _channel =
            channel ?? const MethodChannel('com.beecount.statement_reminders'),
        _open = open ??
            ((uri) => launchUrl(uri, mode: LaunchMode.externalApplication)),
        super(null);

  final MethodChannel _channel;
  final Future<bool> Function(Uri) _open;
  StreamSubscription<CloudUser?>? _session;
  StreamSubscription<BeeCountCloudRealtimeEvent>? _events;
  BeeCountCloudAuthService? _auth;
  String? _owner;
  bool? _supported;
  int _revision = 0;
  Timer? _debounce;
  bool _listening = false;
  bool _ready = false;
  bool _readingTap = false;
  bool _tapAgain = false;
  Map<String, String>? _pending;
  VoidCallback? _launchFailed;

  void bind(BeeCountCloudProvider? cloud) {
    _session?.cancel();
    _events?.cancel();
    _supported = null;
    final auth = cloud?.auth;
    _auth = auth is BeeCountCloudAuthService ? auth : null;
    _authChanged();
    if (cloud == null || _auth == null) return;
    _session = auth!.authStateChanges.listen((_) => _authChanged());
    _events = cloud.realtimeEvents.listen((event) {
      if (event.type == 'connected' || event.type == 'statement_inbox_change') {
        refresh();
      }
    });
    // On a slow network, don't wait for /version to restore a known feature.
    unawaited(loadPersistedCloudCapabilities(cloud).then((values) {
      if (mounted &&
          identical(_auth, auth) &&
          _supported == null &&
          values.contains(_capability)) {
        setSupported(true);
      }
    }));
  }

  void setSupported(bool supported) {
    if (_auth == null) return;
    _supported = supported;
    _authChanged();
  }

  void _authChanged() {
    final next = _auth?.currentUserId;
    _revision++;
    _debounce?.cancel();
    if (next == null ||
        _supported == false ||
        (_owner != null && _owner != next)) {
      _pending = null;
      unawaited(_invoke<void>('clear'));
    }
    if (next != _owner || _supported != true) state = null;
    _owner = next;
    if (next == null) return;
    if (_supported == true) {
      state ??= 0;
      refresh();
    }
    _dispatch();
  }

  Future<T?> _invoke<T>(String method, [Map<String, String>? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  void refresh() {
    if (state == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      final auth = _auth;
      final owner = _owner;
      if (auth == null ||
          owner == null ||
          auth.currentUserId != owner ||
          statementReviewUri(auth.baseUrl) == null) {
        return;
      }
      final revision = ++_revision;
      final l = resolveAppLocalizations(null);
      final ids = await _invoke<List<Object?>>('refresh', {
        'baseUrl': auth.baseUrl,
        'apiPrefix': auth.apiPrefix,
        'userId': owner,
        'sessionKey': auth.sessionStorageKey,
        'title': l.statementReminderTitle,
        'body': l.statementReminderBody,
        'channelName': l.statementInbox,
      });
      if (mounted && revision == _revision && ids != null) state = ids.length;
    });
  }

  void listenForTaps() {
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'tapAvailable') await _readTap();
    });
  }

  /// Only called by the unlocked home after the resume lock check completes.
  Future<bool> resume(VoidCallback launchFailed) async {
    _ready = true;
    _launchFailed = launchFailed;
    refresh();
    if (!_listening) return false;
    return _dispatch() || await _readTap();
  }

  void pause() {
    _ready = false;
    _launchFailed = null;
  }

  Future<bool> _readTap() async {
    if (!_ready) return false;
    if (_readingTap) {
      _tapAgain = true;
      return false;
    }
    _readingTap = true;
    try {
      final tap = await _invoke<Map<Object?, Object?>>('popTap');
      if (!mounted || tap == null) return false;
      const fields = ['baseUrl', 'apiPrefix', 'userId', 'statementId'];
      if (!fields.every((key) => tap[key] is String)) return false;
      _pending = {for (final key in fields) key: tap[key] as String};
      _dispatch();
      return true;
    } finally {
      _readingTap = false;
      if (_tapAgain && mounted) {
        _tapAgain = false;
        unawaited(_readTap());
      }
    }
  }

  bool _dispatch() {
    final tap = _pending;
    final auth = _auth;
    if (!_ready || tap == null || auth == null || _owner == null) return false;
    _pending = null;
    if (tap['baseUrl'] != auth.baseUrl ||
        tap['apiPrefix'] != auth.apiPrefix ||
        tap['userId'] != _owner ||
        _supported == false) {
      return false;
    }
    unawaited(_launch(tap['statementId']));
    return true;
  }

  Future<void> openInbox() => _launch(null);

  Future<void> _launch(String? id) async {
    final auth = _auth;
    if (!_ready ||
        auth == null ||
        _owner == null ||
        auth.currentUserId != _owner) {
      return;
    }
    final uri = statementReviewUri(auth.baseUrl, id);
    if (uri == null) return;
    try {
      if (await _open(uri)) return;
    } on Exception {
      // Do not log a URL, server, or statement identifier.
    }
    _launchFailed?.call();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _session?.cancel();
    _events?.cancel();
    if (_listening) _channel.setMethodCallHandler(null);
    super.dispose();
  }
}
