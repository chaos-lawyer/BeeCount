part of 'sync_engine.dart';

/// 同步健康检查 + 历史种子数据补登。
///
/// `checkSyncHealth` 是云同步页下拉刷新时调用的,对比本地 / server 计数,
/// UI 据此决定是否要触发一次 auto sync。`backfillUntrackedEntities` 给绕
/// 过 changeTracker 插入的本地实体(tag / account / category)补写 create
/// change,让它们能被 push 上去。
///
/// 这两个方法都是公开 API,但**不是** `SyncService` 接口方法,所以可以放
/// 在 extension 里。`getStatus` / `markLocalChanged` / `clearStatusCache`
/// 等 @override 接口实现必须留在主类里。
///
/// 注意:extension 名是 **public**(没有 `_` 前缀)——因为方法本身是 public
/// 且会被外部 caller(beecount_cloud_sync_page.dart)调用,private 扩展
/// 在 library 外不可见。命名特意避开顶层 `SyncEngineStatus` enum,叫
/// `SyncEngineHealthChecks` 区分。
extension SyncEngineHealthChecks on SyncEngine {
  /// A ledger sync also uploads this account's global categories, accounts and tags.
  Future<int> _countPendingUploads(int ledgerId) async {
    final changes = db.localChanges;
    final count = changes.id.count();
    final row = await (db.selectOnly(changes)
          ..addColumns([count])
          ..where(changes.pushedAt.isNull() & changes.ledgerId.isIn([0, ledgerId])))
        .getSingle();
    return row.read(count) ?? 0;
  }

  Future<int> _countRecentConflicts(int ledgerId, String scope) async {
    if (scope.isEmpty) return 0;
    final row = await db.customSelect(
      'SELECT count(*) AS count FROM local_changes WHERE $_conflictPredicate',
      variables: _conflictVariables(ledgerId,scope),
      readsFrom: {db.localChanges},
    ).getSingle();
    return row.read<int>('count');
  }

  /// 同一条查询统计当前账本和全部账本，不把每笔交易读到 Dart。
  /// COUNT 忽略 NULL，交易和预算因此只统计有 syncId 的行。
  Future<(int, int)> _healthCounts(
    d.JoinedSelectStatement query,
    d.Expression<String> key,
    d.Expression<bool> inLedger, {
    bool distinct = false,
  }) async {
    final current = d.CaseWhenExpression<String>(
      cases: [d.CaseWhen(inLedger, then: key)],
    ).count(distinct: distinct);
    final total = key.count(distinct: distinct);
    final row = await (query..addColumns([current, total])).getSingle();
    return (row.read(current)!, row.read(total)!);
  }

  /// 云同步页下拉刷新时用:对比本地 Drift 和 server `/read/ledgers/<id>/stats`
  /// 返回的计数,如果有差异就返回 hasDiff=true,UI 据此决定是否触发一次
  /// auto sync。server 端计数来源跟 web 实际展示一致(从最新 snapshot 读),
  /// 所以对得上 web 就代表"对端用户眼里的真实状态"。
  Future<SyncHealthReport> checkSyncHealth({required int ledgerId}) async {
    final ledger = await (db.select(db.ledgers)
          ..where((l) => l.id.equals(ledgerId)))
        .getSingleOrNull();
    if (ledger == null) {
      return SyncHealthReport.error('本地找不到 ledger=$ledgerId');
    }
    final serverLedgerId = ledger.syncId ?? ledger.id.toString();

    final tx = db.transactions;
    final (localLedgerTx, localTotalTx) = await _healthCounts(
        db.selectOnly(tx), tx.syncId, tx.ledgerId.equals(ledgerId));
    final budgets = db.budgets;
    final (localLedgerBudgets, localTotalBudgets) = await _healthCounts(
        db.selectOnly(budgets), budgets.syncId, budgets.ledgerId.equals(ledgerId));

    // 本账本只数已分配 syncId 的交易的附件，全部账本仍包含所有附件。
    // 已上传按 sha256 去重，未上传按文件名去重。子查询避免大量 IN 占位符。
    final attachments = db.transactionAttachments;
    final ledgerTxIds = _transactionIdsForLedger(ledgerId)
      ..where(tx.syncId.isNotNull());
    final (localLedgerAttachments, localTotalAttachments) = await _healthCounts(
      db.selectOnly(attachments),
      d.coalesce([attachments.cloudSha256, attachments.fileName]),
      attachments.transactionId.isInQuery(ledgerTxIds),
      distinct: true,
    );

    // ---------- 本地 分类自定义图标 ----------
    // user-global,不分账本。跟 server attachment_kind='category_icon' 对齐。
    final localCategoryAttachments = (await (db.select(db.categories)
              ..where((c) => c.iconType.equals('custom'))
              ..where((c) => c.customIconPath.isNotNull()))
            .get())
        .length;

    // ---------- 本地 用户级 ----------
    final localAccounts = (await (db.select(db.accounts)
              ..where((a) => a.syncId.isNotNull()))
            .get())
        .length;
    final localCategories = (await (db.select(db.categories)
              ..where((c) => c.syncId.isNotNull()))
            .get())
        .where((row) => !_localOnlyCategorySeeds.contains(row.syncId))
        .length;
    final localTags =
        (await (db.select(db.tags)..where((t) => t.syncId.isNotNull())).get())
            .length;

    final unpushed = await _countPendingUploads(ledgerId);
    final receiptScope = _receiptScope;
    final conflicts = await _countRecentConflicts(ledgerId, receiptScope);

    // ---------- 远端 /read/ledgers/<id>/stats ----------
    try {
      final stats = await provider.readLedgerStats(ledgerId: serverLedgerId);
      return SyncHealthReport(
        ledgerTx:
            SyncCountPair(local: localLedgerTx, remote: stats.transactionCount),
        ledgerAttachments: SyncCountPair(
            local: localLedgerAttachments, remote: stats.attachmentCount),
        ledgerBudgets:
            SyncCountPair(local: localLedgerBudgets, remote: stats.budgetCount),
        totalTx:
            SyncCountPair(local: localTotalTx, remote: stats.transactionTotal),
        totalAttachments: SyncCountPair(
            local: localTotalAttachments, remote: stats.attachmentTotal),
        totalBudgets:
            SyncCountPair(local: localTotalBudgets, remote: stats.budgetTotal),
        categoryAttachments: SyncCountPair(
            local: localCategoryAttachments,
            remote: stats.categoryAttachmentTotal),
        accounts:
            SyncCountPair(local: localAccounts, remote: stats.accountTotal),
        categories:
            SyncCountPair(local: localCategories, remote: stats.categoryTotal),
        tags: SyncCountPair(local: localTags, remote: stats.tagTotal),
        unpushedChanges: unpushed,
        recentConflicts: _receiptScope == receiptScope ? conflicts : 0,
      );
    } catch (e, st) {
      logger.warning('SyncEngine', 'checkSyncHealth 拉 stats 失败: $e', st);
      return SyncHealthReport(
        ledgerTx: SyncCountPair(local: localLedgerTx, remote: -1),
        ledgerAttachments:
            SyncCountPair(local: localLedgerAttachments, remote: -1),
        ledgerBudgets: SyncCountPair(local: localLedgerBudgets, remote: -1),
        totalTx: SyncCountPair(local: localTotalTx, remote: -1),
        totalAttachments:
            SyncCountPair(local: localTotalAttachments, remote: -1),
        totalBudgets: SyncCountPair(local: localTotalBudgets, remote: -1),
        categoryAttachments:
            SyncCountPair(local: localCategoryAttachments, remote: -1),
        accounts: SyncCountPair(local: localAccounts, remote: -1),
        categories: SyncCountPair(local: localCategories, remote: -1),
        tags: SyncCountPair(local: localTags, remote: -1),
        unpushedChanges: unpushed,
        recentConflicts: _receiptScope == receiptScope ? conflicts : 0,
        error: e.toString(),
      );
    }
  }

  /// 仅修复已有同步历史、但曾绕过 ChangeTracker 创建的本地字典。
  /// 首次注册的上传由正常同步流程负责。恢复尚未完成时，计数差异可能
  /// 只是还没拉到远端删除记录，不能据此把本地种子登记为新增。
  Future<int> backfillUntrackedEntities({required int ledgerId}) async {
    if (ledgerId <= 0 ||
        await appCursor._readRestoreCursor() != null ||
        await appCursor.read() == 0) {
      return 0;
    }

    return _registerUntrackedDictionary(legacyUpload: false);
  }

  /// 仅正常首推处理旧版迁移缺失的 ID，手动补登不生成新 ID。
  Future<int> _registerUntrackedDictionary({
    required bool legacyUpload,
    bool initializeDefaults = false,
    bool seedsOnly = false,
  }) async {
    Set<String>? remaining;
    final count = await db.transaction(() async {
      if (!legacyUpload &&
          (_pullInFlight != null ||
              _fullPullInFlight.isNotEmpty ||
              _userGlobalPushInFlight != null)) {
        return 0;
      }
      // 字典属于用户。已拉取的标记、已推送的回执、旧版非零账本记录
      // 和尚在排队的本地编辑都算已登记，不能再写一条 create。
      final changes = db.localChanges;
      final history = await (db.selectOnly(changes, distinct: true)
            ..addColumns([changes.entityType, changes.entitySyncId])
            ..where(changes.entityType.isIn(
                seedsOnly ? ['category'] : ['account', 'category', 'tag'])))
          .get();
      final known = {
        for (final row in history)
          (row.read(changes.entityType)!, row.read(changes.entitySyncId)!),
      };
      var backfilled = 0;
      Future<void> register(String type, int id, String? syncId) async {
        if (syncId == null || syncId.isEmpty || !known.add((type, syncId))) {
          return;
        }
        await changeTracker.recordUserGlobalChange(
          entityType: type,
          entityId: id,
          entitySyncId: syncId,
          action: legacyUpload && !(initializeDefaults && type == 'category')
              ? 'upsert'
              : 'create',
        );
        backfilled++;
      }

      if (!seedsOnly) {
        for (final tag in await db.select(db.tags).get()) {
          var syncId = tag.syncId;
          if (legacyUpload && syncId == null) {
            syncId = _uuid.v4();
            await (db.update(db.tags)..where((row) => row.id.equals(tag.id)))
                .write(TagsCompanion(syncId: d.Value(syncId)));
          }
          await register('tag', tag.id, syncId);
        }
        for (final account in await db.select(db.accounts).get()) {
          var syncId = account.syncId;
          if (legacyUpload && syncId == null) {
            syncId = _uuid.v4();
            await (db.update(db.accounts)..where((row) => row.id.equals(account.id)))
                .write(AccountsCompanion(syncId: d.Value(syncId)));
          }
          await register('account', account.id, syncId);
        }
      }
      final categories = await (db.select(db.categories)
            ..orderBy([
              (c) => d.OrderingTerm.asc(c.level),
              (c) => d.OrderingTerm.asc(c.id),
            ]))
          .get();
      final skipped = <String>{};
      if (!initializeDefaults) {
        final old = seedsOnly ? <LocalChange>[] : await _unfinishedSeedBackfill();
        final tracked = {
          for (final (type, id) in known)
            if (type == 'category') id,
        }..removeAll(old.map((row) => row.entitySyncId));
        skipped.addAll(await _untouchedSeeds(categories, tracked,
            seedsOnly: seedsOnly));
        await _cancelUnusedSeedBackfill(old, skipped);
      }
      remaining = skipped;
      for (final category in categories) {
        var syncId = category.syncId;
        if (skipped.contains(syncId) ||
            (seedsOnly && !_localOnlyCategorySeeds.contains(syncId))) {
          continue;
        }
        if (legacyUpload && syncId == null) {
          syncId = _uuid.v4();
          await (db.update(db.categories)..where((row) => row.id.equals(category.id)))
              .write(CategoriesCompanion(syncId: d.Value(syncId)));
        }
        await register('category', category.id, syncId);
      }
      return backfilled;
    });
    if (remaining != null) _localOnlyCategorySeeds = remaining!;
    return count;
  }
}
