part of 'page_rule_ledger.dart';

String _digest(Object value) =>
    sha256.convert(utf8.encode(jsonEncode(value))).toString();

String _string(Object? value) => value is String ? value.trim() : '';

String _channel(Object? value) => _string(value)
    .replaceAll(RegExp(r'\s+'), '')
    .replaceAll('（', '(')
    .replaceAll('）', ')')
    .toLowerCase();

int _number(Object? value) => value is int ? value : 0;

/// Read the existing local session snapshot. A background engine has no
/// initialized cloud provider, and initializing auth here could refresh tokens.
class _Scope {
  _Scope(this.owner, this.user, this.review);

  final String owner;
  final String? user;
  final bool review;

  static Future<_Scope> read(SharedPreferences prefs) async {
    final store = CloudServiceStore();
    final config = await store.loadActive();
    final review =
        prefs.getBool(SmartBillingPrefKeys.reviewBeforeSave) ?? false;
    if (config.tracksBeeCountChanges) {
      final cloud = config.type == CloudBackendType.beecountCloud
          ? config
          : await store.loadBeeCountCloud();
      final url =
          _string(cloud?.beecountCloudBaseUrl).replaceFirst(RegExp(r'/$'), '');
      var prefix = _string(cloud?.beecountCloudApiPrefix);
      if (prefix.isEmpty) prefix = '/api/v1';
      if (!prefix.startsWith('/')) prefix = '/$prefix';
      prefix = prefix.replaceFirst(RegExp(r'/$'), '');
      final auth = BeeCountCloudAuthService(baseUrl: url, apiPrefix: prefix);
      try {
        final raw = prefs.getString(auth.sessionStorageKey);
        final user = raw == null ? '' : _string(jsonDecode(raw)['userId']);
        if (url.isNotEmpty && user.isNotEmpty) {
          return _Scope(_digest(['cloud', url, prefix, user]), user, review);
        }
      } catch (_) {
        // An invalidated session must never fall back to a local rule.
      } finally {
        auth.dispose();
      }
      return _Scope('', null, review);
    }
    if (config.type == CloudBackendType.local &&
        (prefs.getString('cloud_active_type') ?? 'local') != 'local') {
      return _Scope('', null, review);
    }
    return _Scope(
        _digest([
          'page-v1',
          config.type.name,
          config.webdavUrl,
          config.webdavUsername,
          config.webdavRemotePath,
          config.supabaseUrl,
          config.supabaseEmail,
          config.s3Endpoint,
          config.s3Bucket,
        ]),
        null,
        review);
  }
}

String _ledgerKey(Ledger ledger) => _digest([
      ledger.syncId ??
          'local-${ledger.id}-${ledger.createdAt.millisecondsSinceEpoch}',
      ledger.isShared,
      ledger.myRole,
      ledger.ownerUserId,
    ]);

/// Id and key must BOTH match. The generated initial ledger has no syncId,
/// so its key also binds the local creation timestamp.
class _Choice {
  _Choice(this.id, this.name, this.syncId, [this.parent]);
  final String? parent;
  final int id;
  final String name;
  final String? syncId;

  String get key => _digest([id, syncId ?? name]);

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'key': key};
}

class _Choices {
  _Choices(this.ledger, this.accounts, this.categories);
  final Ledger ledger;
  final List<_Choice> accounts, categories;

  Map<String, dynamic> toMap() => {
        'id': ledger.id,
        'key': _ledgerKey(ledger),
        'currency': ledger.currency,
        'name': ledger.name,
        'accounts': accounts.map((a) => a.toMap()).toList(),
        'categories': categories.map((a) => a.toMap()).toList(),
      };

  /// A popup must not apply an id which was reassigned after presentation.
  String get revision => _digest([
        for (final group in [accounts, categories])
          (group.map((e) => _digest([e.key, e.name])).toList()..sort()),
      ]);

  Map<String, dynamic> popup(AiRecognitionDraft draft) => {
        'categoryId': draft.categoryId,
        'accountId': draft.accountId,
        'note': draft.note ?? '',
        'categories': [
          for (final e in categories) {'id': e.id, 'name': e.name}
        ],
        'accounts': [
          for (final e in accounts) {'id': e.id, 'name': e.name}
        ],
      };

  _Choice? find(List<_Choice> values, Object? id, Object? key) {
    final matches = values.where((e) => e.id == id && e.key == key);
    return matches.length == 1 ? matches.single : null;
  }

  static Future<List<_Choices>> load(BeeDatabase db, _Scope scope,
      {int? ledgerId}) async {
    if (scope.owner.isEmpty) return [];
    final query = db.select(db.ledgers);
    if (ledgerId != null) query.where((l) => l.id.equals(ledgerId));
    final ledgers = (await query.get()).where((l) =>
        l.currency == 'CNY' &&
        canRecordInLedger(l) &&
        (!l.isShared ||
            (l.syncId?.isNotEmpty == true &&
                scope.user != null &&
                (l.myRole != 'owner' ||
                    l.ownerUserId == null ||
                    l.ownerUserId == scope.user))));
    if (ledgers.isEmpty) return [];
    final accounts = (await (db.select(db.accounts)
              ..where((a) => a.hidden.equals(false) & a.currency.equals('CNY'))
              ..orderBy([(a) => OrderingTerm.asc(a.sortOrder)]))
            .get())
        .map((a) => _Choice(a.id, a.name, a.syncId))
        .toList();
    final rows = await (db.select(db.categories)
          ..where((c) => c.kind.equals('expense'))
          ..orderBy([(c) => OrderingTerm.asc(c.sortOrder)]))
        .get();
    final ids = {for (final c in rows) c.id: c.syncId};
    final categories = rows
        .map((c) => _Choice(c.id, c.name, c.syncId, ids[c.parentId]))
        .toList();
    List<_Choice> enabled(Ledger l, List<_Choice> all) =>
        LedgerCategoryPreferences.fromLedger(l).choices(all,
            id: (c) => c.syncId, parent: (c) => c.parent);
    final editorIds = ledgers
        .where((l) => l.isShared && l.myRole == 'editor')
        .map((l) => l.syncId!)
        .toSet();
    final editorAccounts = <String, List<_Choice>>{};
    final editorCategories = <String, List<_Choice>>{};
    if (editorIds.isNotEmpty) {
      final rows = await (db.select(db.sharedLedgerAccounts)
            ..where((a) =>
                a.ledgerSyncId.isIn(editorIds) &
                a.hidden.equals(false) &
                a.excludeFromTotal.equals(false) &
                a.currency.equals('CNY')))
          .get();
      for (final a in rows) {
        (editorAccounts[a.ledgerSyncId] ??= [])
            .add(_Choice(syntheticIdForSyncId(a.syncId), a.name, a.syncId));
      }
      final cats = await (db.select(db.sharedLedgerCategories)
            ..where((c) =>
                c.ledgerSyncId.isIn(editorIds) & c.kind.equals('expense'))
            ..orderBy([(c) => OrderingTerm.asc(c.sortOrder)]))
          .get();
      for (final c in cats) {
        (editorCategories[c.ledgerSyncId] ??= [])
            .add(_Choice(syntheticIdForSyncId(c.syncId), c.name, c.syncId, c.parentSyncId));
      }
    }
    return [
      for (final l in ledgers)
        if (l.isShared && l.myRole == 'editor')
          _Choices(l, editorAccounts[l.syncId] ?? [],
              enabled(l, editorCategories[l.syncId] ?? []))
        else
          _Choices(l, accounts, enabled(l, categories)),
    ];
  }
}
