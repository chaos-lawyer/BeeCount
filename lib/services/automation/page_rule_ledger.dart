import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter_cloud_sync/flutter_cloud_sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../data/db.dart';
import '../../data/ledger_category_preferences.dart';
import '../../data/repositories/base_repository.dart';
import '../../data/repositories/local/local_repository.dart';
import '../../data/repositories/local/local_transaction_repository.dart';
import '../../providers.dart';
import '../../utils/shared_ledger_picker_filter.dart';
import '../ai/task_center/ai_duplicate_candidates.dart';
import '../ai/task_center/ai_task_models.dart';

part 'page_rule_mapping.dart';

typedef _Map = Map<String, dynamic>;

/// Deterministic on-device receipts enter the existing task center directly.
/// A new task, its draft, the transaction and its outbox row commit together.
/// No AI dispatch, screenshots, order numbers or original screen text.
class PageRuleLedger {
  PageRuleLedger(this._container, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final ProviderContainer _container;
  final DateTime Function() _now;
  BeeDatabase get _db => _container.read(databaseProvider);
  BaseRepository get _repo => _container.read(repositoryProvider);
  static const _prefix = 'page-';
  static const _freshMs = 10 * 60 * 1000;
  static final _strong = RegExp(r'^[0-9a-f]{64}$');

  static bool isPageId(String id) => id.startsWith(_prefix);
  static String _syncId(String id) =>
      const Uuid().v5(Namespace.url.value, 'beecount/page-rule/$id');
  static _Map _meta(AiRecognitionDraft draft) =>
      jsonDecode(draft.rawBillJson) as _Map;

  static Future<({String owner, String? user})> currentIdentity() async {
    final scope = await _Scope.read(await SharedPreferences.getInstance());
    return (owner: scope.owner, user: scope.user);
  }

  static Future<String> currentOwner() async => (await currentIdentity()).owner;

  static bool visibleTo(AiTaskWithDrafts item, String owner) {
    if (item.task.sourceType != AiTaskSourceType.pageRule) return true;
    if (owner.isEmpty || item.drafts.length != 1) return false;
    try {
      return _meta(item.drafts.single)['owner'] == owner;
    } catch (_) {
      return false;
    }
  }

  static _Map _reject(String reason, [String status = 'skipped']) => {
        'status': status,
        'reason': reason,
        'canConfirm': false,
        'canUndo': false
      };

  Future<Map<String, dynamic>> handle(Map<String, dynamic> input) async {
    final op = _string(input['op']);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final scope = await _Scope.read(prefs);
      if (op == 'options') {
        final choices = await _Choices.load(_db, scope);
        return {
          'owner': scope.owner,
          'reviewRequired': scope.review ||
              _container.read(smartBillingReviewBeforeSaveProvider),
          'ledgers': choices.map((c) => c.toMap()).toList(),
        };
      }
      if (scope.owner.isEmpty) return _reject('scope');
      if (op == 'history') {
        final items = await (_db.select(_db.aiRecognitionTasks)
              ..where((t) => t.sourceType.equals(AiTaskSourceType.pageRule))
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
            .get();
        if (items.isEmpty) return {'items': <_Map>[]};
        final drafts = await (_db.select(_db.aiRecognitionDrafts)
              ..where((d) => d.id.like('page-%')))
            .get();
        final byId = {for (final d in drafts) d.taskId: d};
        return {
          'items': [
            for (final t in items)
              if (byId[t.id] case final d?)
                if (_meta(d)['owner'] == scope.owner) _result(t, d),
          ],
        };
      }

      // Resolve local tracking policy before opening a write transaction.
      // This provider reads SharedPreferences only, even on a cold start.
      await _container.read(activeCloudConfigProvider.future);
      final answer = await _db.transaction(() async {
        if (op == 'bill') return _ingest(input, scope);
        final id = _string(input['taskId']);
        final item = await _read(id, scope);
        if (item == null) return _reject('missing');
        final t = item.task;
        final d = item.drafts.single;
        final result = _result(t, d);
        if (op == 'get') return result;
        if (op == 'undo') return _undo(t, d, scope);
        if (op == 'endEdit') {
          if (d.status == AiDraftStatus.confirming) {
            await _draftStatus(id, AiDraftStatus.pending);
          }
          return result;
        }
        if (d.status != AiDraftStatus.pending ||
            t.status != AiTaskStatus.pendingReview) {
          return _reject('changed');
        }
        if (op == 'ignore') {
          await _finish(id, AiTaskStatus.discarded, AiDraftStatus.discarded);
          return {...result, 'status': 'ignored', 'canConfirm': false};
        }
        final meta = _meta(d);
        final target = await _target(d.ledgerId, meta, scope);
        if (target == null) return _reject('scope');
        if (op == 'beginEdit') {
          await _draftStatus(id, AiDraftStatus.confirming);
          return {...result, 'status': 'editing'};
        }
        if (op == 'confirm' || op == 'reviewed') {
          if (op == 'confirm' && result['canConfirm'] != true) return result;
          final account =
              target.find(target.accounts, d.accountId, meta['accountKey']);
          final category =
              target.find(target.categories, d.categoryId, meta['categoryKey']);
          if (account == null || category == null || d.currencyCode != 'CNY') {
            return _reject('mapping');
          }
          final duplicate = await candidateFor(_db, d);
          if (duplicate != null &&
              (op != 'reviewed' ||
                  !d.warnings.contains(AiDraftWarning.possibleDuplicate))) {
            await _flagDuplicate(d);
            return {...result, 'canConfirm': false, 'reason': 'duplicate'};
          }
          var effective = d;
          final edits = input['edits'];
          if (edits != null) {
            if (op != 'confirm' ||
                edits is! Map ||
                meta['popupRevision'] != target.revision) {
              return _reject('changed');
            }
            final selected =
                target.accounts.where((v) => v.id == edits['accountId']);
            final categories =
                target.categories.where((v) => v.id == edits['categoryId']);
            final note = _string(edits['note'] ?? d.note);
            if (selected.length != 1 ||
                categories.length != 1 ||
                note.length > 256) {
              return _reject('mapping');
            }
            meta['accountKey'] = selected.single.key;
            meta['categoryKey'] = categories.single.key;
            effective = d.copyWith(
              categoryId: Value(categories.single.id),
              categoryName: Value(categories.single.name),
              accountId: Value(selected.single.id),
              accountName: Value(selected.single.name),
              note: Value(note.isEmpty ? null : note),
              rawBillJson: jsonEncode(meta),
            );
          }
          return _book(t, effective, scope, automatic: false);
        }
        return _reject('invalid');
      });
      if (answer['status'] == 'booked' || answer['status'] == 'undone') {
        final ledgerId = _number(answer['ledgerId']);
        _container.read(statsRefreshProvider.notifier).state++;
        _container.read(ledgerListRefreshProvider.notifier).state++;
        _container.read(syncStatusRefreshProvider.notifier).state++;
        _container.invalidate(countsForLedgerProvider(ledgerId));
      }
      return answer;
    } catch (_) {
      // Never include an exception string or a platform payload in diagnostics.
      return _reject('unavailable', 'error');
    }
  }

  Future<AiTaskWithDrafts?> _read(String id, _Scope scope) async {
    if (!isPageId(id)) return null;
    final t = await (_db.select(_db.aiRecognitionTasks)
          ..where((t) =>
              t.id.equals(id) & t.sourceType.equals(AiTaskSourceType.pageRule)))
        .getSingleOrNull();
    if (t == null) return null;
    final d = await (_db.select(_db.aiRecognitionDrafts)
          ..where((d) => d.id.equals(id) & d.taskId.equals(id)))
        .getSingleOrNull();
    if (d == null || _meta(d)['owner'] != scope.owner) return null;
    return AiTaskWithDrafts(task: t, drafts: [d]);
  }

  Future<_Choices?> _target(int id, Map values, _Scope scope) async {
    final rows = await _Choices.load(_db, scope, ledgerId: id);
    if (rows.length != 1 ||
        values['ledgerKey'] != _ledgerKey(rows.single.ledger)) {
      return null;
    }
    return rows.single;
  }

  _Map _result(AiRecognitionTask t, AiRecognitionDraft d) {
    final meta = _meta(d);
    final status = switch (t.status) {
      AiTaskStatus.autoBooked || AiTaskStatus.confirmed => 'booked',
      AiTaskStatus.cancelled => 'undone',
      AiTaskStatus.discarded => 'ignored',
      _ => 'pending',
    };
    // A user-selected account still needs individual review. Its warning
    // blocks bulk confirmation, but a single explicit tap is allowed when
    // there is no other issue (including a later duplicate warning).
    final warnings = d.warnings;
    final canConfirm = t.status == AiTaskStatus.pendingReview &&
        d.status == AiDraftStatus.pending &&
        (warnings.isEmpty ||
            (meta['confirmDefaultAccount'] == true &&
                warnings.length == 1 &&
                warnings.single == AiDraftWarning.pageReview));
    return {
      'taskId': t.id,
      'status': status,
      'ruleId': meta['ruleId'],
      'app': meta['app'],
      'page': meta['page'],
      'merchant': d.note ?? '',
      'amountCents': (d.amount * 100).round(),
      'category': d.categoryName ?? '',
      'account': d.accountName ?? '',
      'capturedAt': meta['capturedAt'],
      'occurredAt': meta['occurredAt'],
      'canConfirm': canConfirm,
      'canUndo': t.status == AiTaskStatus.autoBooked,
      'reason': status == 'pending'
          ? (warnings.contains(AiDraftWarning.possibleDuplicate)
              ? 'duplicate'
              : meta['reason'])
          : '',
      'ledgerId': d.ledgerId,
      'transactionId': d.confirmedTransactionId,
    };
  }

  Future<_Map> _ingest(_Map input, _Scope scope) async {
    final rule = input['rule'];
    final app = _string(input['app']);
    final page = _string(input['page']);
    final cents = _number(input['amountCents']);
    final captured = _number(input['capturedAt']);
    final happened = _number(input['occurredAt']);
    final now = _now();
    final stamp = now.millisecondsSinceEpoch;
    final merchant = _string(input['merchant']);
    final pickedNote = _string(input['note']);
    final defaultNote = rule is Map ? _string(rule['defaultNote']) : '';
    final effectiveNote = () {
      if (pickedNote.isNotEmpty) {
        return merchant.isNotEmpty && merchant != pickedNote
            ? '$merchant · $pickedNote'
            : pickedNote;
      }
      if (defaultNote.isNotEmpty) {
        return merchant.isNotEmpty && merchant != defaultNote
            ? '$merchant · $defaultNote'
            : defaultNote;
      }
      return merchant;
    }();
    final isCustom = page == 'custom';
    if (rule is! Map ||
        app.isEmpty ||
        !const {'success', 'detail', 'custom'}.contains(page) ||
        rule['app'] != app ||
        rule['page'] != page ||
        rule['currency'] != 'CNY' ||
        _string(rule['id']).isEmpty ||
        rule['id'] != input['ruleId'] ||
        rule['enabled'] == false ||
        (rule.containsKey('defaultAccount') &&
            rule['defaultAccount'] is! bool) ||
        cents <= 0 ||
        cents > 999999999999 ||
        merchant.length > 256 ||
        effectiveNote.length > 256 ||
        captured <= 0 ||
        (stamp - captured).abs() > _freshMs) {
      return _reject('invalid');
    }
    if (rule['owner'] != scope.owner) return _reject('scope');

    final hash = _string(input['orderHash']).toLowerCase();
    final strong = _strong.hasMatch(hash);
    // Without a trusted order id, only exact delivery retries share a key.
    // Two purchases of the same amount must remain distinguishable.
    final key = _digest([
      scope.owner,
      app,
      strong
          ? hash
          : [
              page,
              cents,
              happened,
              captured,
              merchant,
              _channel(input['channel'])
            ]
    ]);
    final id = '$_prefix$key';
    final existing = await _read(id, scope);
    if (existing != null) {
      final old = existing.drafts.single;
      if (_number(_meta(old)['cents']) != cents ||
          old.ledgerId != rule['ledgerId']) {
        return _reject('conflict', 'error');
      }
      return {
        ..._result(existing.task, old),
        'status': 'duplicate',
        'canConfirm': false
      };
    }
    if (strong && await _repo.getTransactionBySyncId(_syncId(id)) != null) {
      return _reject('duplicate', 'duplicate');
    }
    if (happened > 0 &&
        (stamp - happened > _freshMs || happened > stamp + 60000)) {
      return _reject('history');
    }
    final ledgerId = _number(rule['ledgerId']);
    final target = await _target(ledgerId, rule, scope);
    if (target == null) return _reject('scope');
    final channel = _channel(input['channel']);
    final defaultAccount = rule['defaultAccount'] == true;
    final mapped = channel.isNotEmpty && _channel(rule['channel']) == channel;
    final account = !defaultAccount && !mapped && !(isCustom && _number(rule['accountId']) != 0)
        ? null
        : target.find(target.accounts, rule['accountId'], rule['accountKey']);
    final category =
        target.find(target.categories, rule['categoryId'], rule['categoryKey']);
    final safe = input['safe'] == true && _string(input['reason']).isEmpty;
    final missingOrder = !strong && input['reason'] == 'missingOrder';
    final warnings = <String>[
      if (account == null) AiDraftWarning.missingAccount,
      if (category == null) AiDraftWarning.fallbackCategory,
      if (!isCustom && happened <= 0) AiDraftWarning.pageTime,
      if (!isCustom && (defaultAccount || (!safe && !missingOrder)))
        AiDraftWarning.pageReview,
    ];
    final reason = account == null || category == null
        ? 'mapping'
        : !isCustom && happened <= 0
            ? 'time'
            : !isCustom && (defaultAccount || !safe || !strong)
                ? 'review'
                : '';
    final meta = {
      'owner': scope.owner,
      'ledgerKey': rule['ledgerKey'],
      'accountKey': account?.key,
      'categoryKey': category?.key,
      'app': app,
      'page': page,
      'ruleId': rule['id'],
      if (defaultAccount &&
          rule['inferredDetail'] != true &&
          (safe || missingOrder || input['reason'] == 'channel'))
        'confirmDefaultAccount': true,
      if (input['mode'] == 'popup') 'popupRevision': target.revision,
      'capturedAt': captured,
      'occurredAt': happened,
      'cents': cents,
      'reason': reason,
    };
    final draft = AiRecognitionDraftsCompanion.insert(
      id: id,
      taskId: id,
      type: 'expense',
      status: AiDraftStatus.pending,
      ledgerId: ledgerId,
      amount: cents / 100,
      currencyCode: const Value('CNY'),
      happenedAt: DateTime.fromMillisecondsSinceEpoch(
          happened > 0 ? happened : captured),
      note: Value(effectiveNote.isEmpty ? null : effectiveNote),
      accountId: Value(account?.id),
      accountName: Value(account?.name),
      categoryId: Value(category?.id),
      categoryName: Value(category?.name),
      attachSourceImage: const Value(false),
      rawBillJson: Value(jsonEncode(meta)),
      warningsJson: Value(jsonEncode(warnings)),
    );
    await _db
        .into(_db.aiRecognitionTasks)
        .insert(AiRecognitionTasksCompanion.insert(
          id: id,
          sourceType: AiTaskSourceType.pageRule,
          status: AiTaskStatus.pendingReview,
          landingMode: AiTaskLandingMode.review,
          targetLedgerId: ledgerId,
          targetLedgerName: Value(target.ledger.name),
          providerLabel: Value(_string(rule['name'])),
          autoAddAttachment: const Value(false),
          createdAt: Value(now),
          updatedAt: Value(now),
          finishedAt: Value(now),
        ));
    await _db.into(_db.aiRecognitionDrafts).insert(draft);
    final item = (await _read(id, scope))!;
    final d = item.drafts.single;
    if (await candidateFor(_db, d) != null) {
      await _flagDuplicate(d);
      return {
        ..._result(item.task, d),
        'canConfirm': false,
        'reason': 'duplicate'
      };
    }
    final canAuto = input['mode'] == 'auto' &&
        !scope.review &&
        !_container.read(smartBillingReviewBeforeSaveProvider) &&
        safe &&
        warnings.isEmpty &&
        (isCustom
            ? (account != null && category != null)
            : (!defaultAccount &&
                rule['verified'] == true &&
                page == 'success' &&
                strong &&
                (captured - happened).abs() <= _freshMs));
    if (canAuto) return _book(item.task, d, scope, automatic: true);
    final result = _result(item.task, d);
    if (input['mode'] == 'popup' && result['canConfirm'] == true) {
      result['choices'] = target.popup(d);
    }
    return result;
  }

  /// Same-day matches are review hints. Only the source order/receipt ID
  /// identifies a replay, even when amount and payment method match.
  static Future<({Transaction? booked, AiRecognitionDraft? pending})?>
      candidateFor(BeeDatabase db, AiRecognitionDraft d) async {
    final matches = await (db.select(db.transactions)
          ..where((t) =>
              t.ledgerId.equals(d.ledgerId) &
              t.type.equals(d.type) &
              t.happenedAt.onTransactionDay(d.happenedAt) &
              t.amount.isBetweenValues(d.amount - 0.004, d.amount + 0.004) &
              (t.currencyCode.isNull() | t.currencyCode.equals('CNY'))))
        .get();
    final booked = AiDuplicateCandidates.bestBooked(d, matches);
    if (booked != null) return (booked: booked, pending: null);
    final pending = await (db.select(db.aiRecognitionDrafts)
          ..where((t) =>
              t.status.isIn([AiDraftStatus.pending, AiDraftStatus.confirming]) &
              t.ledgerId.equals(d.ledgerId) &
              t.type.equals(d.type) &
              t.id.equals(d.id).not() &
              t.happenedAt.onTransactionDay(d.happenedAt) &
              t.amount.isBetweenValues(d.amount - 0.004, d.amount + 0.004) &
              (t.currencyCode.isNull() | t.currencyCode.equals('CNY'))))
        .get();
    final owner = _meta(d)['owner'];
    final other = AiDuplicateCandidates.bestPending(
        d,
        pending
            .where((row) => !isPageId(row.id) || _meta(row)['owner'] == owner));
    return other == null ? null : (booked: null, pending: other);
  }

  Future<void> _flagDuplicate(AiRecognitionDraft d) async {
    if (d.warnings.contains(AiDraftWarning.possibleDuplicate)) return;
    await (_db.update(_db.aiRecognitionDrafts)..where((r) => r.id.equals(d.id)))
        .write(AiRecognitionDraftsCompanion(
            warningsJson: Value(jsonEncode([
      ...d.warnings,
      AiDraftWarning.possibleDuplicate,
    ]))));
  }

  Future<_Map> _book(AiRecognitionTask task, AiRecognitionDraft d, _Scope scope,
      {required bool automatic}) async {
    final repo = _repo;
    final syncId = _syncId(task.id);
    if (await repo.getTransactionBySyncId(syncId) != null) {
      return _reject('duplicate', 'duplicate');
    }
    final editor = (d.accountId ?? 0) < 0;
    if (d.accountId == null ||
        d.categoryId == null ||
        editor != (d.categoryId! < 0)) {
      return _reject('mapping');
    }
    String? accountOverride, categoryOverride;
    if (editor) {
      final target = await _target(d.ledgerId, _meta(d), scope);
      accountOverride = target
          ?.find(target.accounts, d.accountId, _meta(d)['accountKey'])
          ?.syncId;
      categoryOverride = target
          ?.find(target.categories, d.categoryId, _meta(d)['categoryKey'])
          ?.syncId;
      if (accountOverride == null || categoryOverride == null) {
        return _reject('mapping');
      }
    }
    final id = await repo.addTransaction(
      ledgerId: d.ledgerId,
      type: 'expense',
      amount: d.amount,
      happenedAt: d.happenedAt,
      note: d.note,
      currencyCode: 'CNY',
      nativeAmount: d.amount,
      accountId: editor ? null : d.accountId,
      categoryId: editor ? null : d.categoryId,
      accountSyncIdOverride: accountOverride,
      categorySyncIdOverride: categoryOverride,
      syncId: syncId,
    );
    if (scope.user != null && repo is LocalRepository) {
      await repo.markTxAuthor(txId: id, userId: scope.user!, isCreate: true);
    }
    final tx = (await repo.getTransactionById(id))!;
    final meta = _meta(d)..['snapshot'] = _digest(tx.toJson());
    final updated = d.copyWith(
      status: automatic ? AiDraftStatus.autoBooked : AiDraftStatus.confirmed,
      confirmedTransactionId: Value(id),
      rawBillJson: jsonEncode(meta),
    );
    await _db.update(_db.aiRecognitionDrafts).replace(updated);
    final completed = task.copyWith(
      status: automatic ? AiTaskStatus.autoBooked : AiTaskStatus.confirmed,
      landingMode:
          automatic ? AiTaskLandingMode.autoBook : AiTaskLandingMode.review,
      updatedAt: _now(),
    );
    await _db.update(_db.aiRecognitionTasks).replace(completed);
    return _result(completed, updated);
  }

  Future<_Map> _undo(
      AiRecognitionTask t, AiRecognitionDraft d, _Scope scope) async {
    final id = d.confirmedTransactionId;
    if (id == null ||
        t.status != AiTaskStatus.autoBooked ||
        d.status != AiDraftStatus.autoBooked) {
      return _reject('changed');
    }
    final meta = _meta(d);
    final target = await _target(d.ledgerId, meta, scope);
    if (target == null) return _reject('scope');
    final tx = await _repo.getTransactionById(id);
    if (tx == null ||
        tx.ledgerId != d.ledgerId ||
        tx.syncId != _syncId(t.id) ||
        meta['snapshot'] != _digest(tx.toJson()) ||
        (await _repo.getAttachmentsByTransaction(id)).isNotEmpty ||
        (await _repo.getTagsForTransaction(id)).isNotEmpty ||
        (_repo is LocalRepository &&
            (await (_repo as LocalRepository).getSettlementReceipts(tx))
                .isNotEmpty)) {
      return _reject('changed');
    }
    await _repo.deleteTransaction(id);
    await _finish(t.id, AiTaskStatus.cancelled, AiDraftStatus.discarded);
    return {
      ..._result(t, d),
      'status': 'undone',
      'canUndo': false,
      'transactionId': null
    };
  }

  Future<void> _draftStatus(String id, String status) async {
    await (_db.update(_db.aiRecognitionDrafts)..where((d) => d.id.equals(id)))
        .write(AiRecognitionDraftsCompanion(status: Value(status)));
  }

  Future<void> _finish(String id, String taskStatus, String draftStatus) async {
    await (_db.update(_db.aiRecognitionDrafts)..where((d) => d.id.equals(id)))
        .write(AiRecognitionDraftsCompanion(
            status: Value(draftStatus),
            confirmedTransactionId: const Value(null)));
    await (_db.update(_db.aiRecognitionTasks)..where((t) => t.id.equals(id)))
        .write(AiRecognitionTasksCompanion(
            status: Value(taskStatus), updatedAt: Value(_now())));
  }
}
