import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:beecount/cloud/sync/change_tracker.dart';
import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/services/data/recurring_transaction_service.dart';
import 'package:beecount/services/export/config_export_service.dart';
import 'package:beecount/services/export/ledger_backup.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
      'v42 rules and backups retain the last posting and default to automatic execution',
      () async {
    final root = await Directory.systemTemp.createTemp('recurring-v42-');
    addTearDown(() => root.delete(recursive: true));
    final file = File('${root.path}/old.sqlite');
    final previous = BeeDatabase.forTesting(NativeDatabase(file));
    final writer = LocalRepository(previous);
    final ledger =
        await writer.createLedger(name: 'Household', currency: 'CNY');
    final date = DateTime(2025, 3, 6);
    await writer.addRecurringTransaction(
      ledgerId: ledger,
      type: 'income',
      amount: 500,
      frequency: 'monthly',
      interval: 1,
      startDate: date,
      lastGeneratedDate: date,
    );
    for (final column in [
      'execution_mode',
      'reminder_days',
      'notify_after',
      'posted_notice_at',
      'posted_notice_amount',
      'posted_notice_currency',
      'last_skipped_date',
    ]) {
      await previous.customStatement(
          'ALTER TABLE recurring_transactions DROP COLUMN $column');
    }
    await previous.customStatement('PRAGMA user_version = 42');
    final archive = await Directory('${root.path}/snapshot').create();
    final manifest = await LedgerBackup.snapshot(previous, archive);
    await LedgerBackup.finish(archive, {...manifest, 'schema': 42}, 0);
    await previous.close();
    final zip = File('${root.path}/snapshot.zip');
    final encoder = ZipFileEncoder()..create(zip.path);
    await for (final entry in archive.list(recursive: true)) {
      if (entry is File) {
        await encoder.addFile(
            entry,
            entry.uri.pathSegments
                .skip(archive.uri.pathSegments.length - 1)
                .join('/'));
      }
    }
    await encoder.close();
    expect((await LedgerBackup.verify(zip, root)).transactions, 0);

    final current = BeeDatabase.forTesting(NativeDatabase(file));
    addTearDown(current.close);
    final repo = LocalRepository(current);
    final row = (await repo.getAllRecurringTransactions()).single;
    expect(row.executionMode, 'auto');
    expect(row.reminderDays, isNull);
    expect(row.notifyAfter, isFalse);
    expect(row.postedNoticeAt, isNull);
    expect(row.consumedThrough, date);
    expect(
        await RecurringTransactionService(repo)
            .generatePendingTransactions(now: date),
        isEmpty);
  });

  group('local decisions', () {
    late LocalRepository repo;
    late BeeDatabase db;
    late int ledger;
    late ChangeTracker tracker;
    late DateTime today;
    DateTime day(int delta) =>
        DateTime(today.year, today.month, today.day + delta);

    setUp(() async {
      today = RecurringTransactionService.dateOnly(DateTime.now());
      db = BeeDatabase.forTesting(NativeDatabase.memory());
      tracker = ChangeTracker(db);
      repo = LocalRepository(db, changeTracker: tracker);
      ledger = await repo.createLedger(name: 'Household', currency: 'CNY');
    });
    tearDown(() => db.close());

    Future<RecurringTransaction> read() async =>
        (await repo.getAllRecurringTransactions()).single;

    Future<RecurringTransaction> create(String mode,
        {int lead = 3, int start = 0, int? end, int? account}) async {
      await repo.addRecurringTransaction(
        ledgerId: ledger,
        type: 'expense',
        amount: 83,
        frequency: 'daily',
        interval: 1,
        startDate: day(start),
        endDate: end == null ? null : day(end),
        accountId: account,
        executionMode: mode,
        reminderDays: lead,
        notifyAfter: true,
      );
      return read();
    }

    Future<bool> act(RecurringTransaction row, String action, int offset,
            {double? amount}) =>
        repo.resolveRecurringOccurrence(
            rule: row,
            scheduledDate: day(offset),
            action: action,
            amount: amount);

    DateTime? next(RecurringTransaction rule) =>
        RecurringTransactionService.nextActionDate(rule, today);

    for (final mode in ['confirm', 'remind']) {
      test(
          '$mode keeps the first overdue occurrence pending until explicitly resolved',
          () async {
        final row = await create(mode, start: -2, end: -1);
        expect(next(row), day(-2));
        final service = RecurringTransactionService(repo);
        expect(await service.generatePendingTransactions(now: today), isEmpty);
        expect(
            await repo.generateRecurringOccurrence(
                recurringId: row.id, scheduledDate: day(-2)),
            isNull);
        expect(await act(row, 'skip_occurrence', -1), isFalse);
        if (mode == 'remind') {
          expect(row.notifyAfter, isFalse);
          expect(await act(row, 'confirm_occurrence', -2), isFalse);
        }
        expect(await act(row, 'skip_occurrence', -2), isTrue);
        expect(await act(row, 'skip_occurrence', -2), isFalse);
        final second = await read();
        expect(second.lastGeneratedDate, isNull);
        expect(second.lastSkippedDate, day(-2));
        expect(next(second), day(-1));
        expect(await act(second, 'skip_occurrence', -1), isTrue);
        expect(next(await read()), isNull);
        expect(await repo.getTransactionsByLedger(ledger), isEmpty);
      });
    }

    test(
        'concurrent confirmations only post once and never edit the template amount',
        () async {
      final row = await create('confirm', start: -1);
      for (final invalid in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
            await act(row, 'confirm_occurrence', -1, amount: invalid), isFalse);
      }
      expect(await act(row, 'confirm_occurrence', 0), isFalse);
      final accepted = await Future.wait([
        act(row, 'confirm_occurrence', -1, amount: 46.50),
        act(row, 'confirm_occurrence', -1, amount: 46.50),
      ]);
      expect(accepted, unorderedEquals([true, false]));
      final tx = (await repo.getTransactionsByLedger(ledger)).single;
      expect(tx.amount, 46.5);
      expect(tx.recurringId, row.id);
      expect(tx.happenedAt, day(-1));
      final changes = await tracker.getUnpushedChangesForLedger(ledger);
      expect(changes.where((c) => c.entityType == 'transaction'), hasLength(1));
      final nextRow = await read();
      expect(nextRow.amount, 83);
      expect(nextRow.lastGeneratedDate, day(-1));
      expect(nextRow.postedNoticeAt, day(-1));
      expect(nextRow.postedNoticeAmount, 46.50);
      expect(next(nextRow), today);
      expect(await act(nextRow, 'dismiss_notice', 0), isFalse);
      expect(await act(nextRow, 'confirm_occurrence', 0), isTrue);
      expect(await act(nextRow, 'dismiss_notice', -1), isFalse);
      final posted = await read();
      expect(posted.postedNoticeAmount, 83);
      expect(await act(posted, 'dismiss_notice', 0), isTrue);
      expect(await act(posted, 'dismiss_notice', 0), isFalse);
      final dismissed = await read();
      expect(dismissed.postedNoticeAt, isNull);
      expect(dismissed.postedNoticeAmount, isNull);
      expect(dismissed.postedNoticeCurrency, isNull);
      expect(dismissed.lastGeneratedDate, today);
      expect(next(dismissed), day(1));
    });

    test(
        'automatic skips consume a future date without recording a transaction',
        () async {
      final row = await create('auto', start: 1);
      expect(await act(row, 'skip_occurrence', 1), isTrue);
      final service = RecurringTransactionService(repo);
      expect(await service.generatePendingTransactions(now: day(1)), isEmpty);
      final generated = await service.generatePendingTransactions(now: day(2));
      expect(generated.single.happenedAt, day(2));
      final posted = await read();
      expect(posted.postedNoticeAt, day(2));
      expect(posted.postedNoticeAmount, row.amount);
      expect(posted.consumedThrough, day(2));
      expect(next(posted), day(3));
    });

    test('rejects invalid options, early, stale and paused confirmations',
        () async {
      await expectLater(create('bad'), throwsArgumentError);
      await expectLater(create('confirm', lead: 366), throwsRangeError);
      await expectLater(create('confirm', lead: -1), throwsRangeError);
      final row = await create('confirm', start: 1, lead: 365);
      expect(await act(row, 'confirm_occurrence', 1), isFalse);
      await repo.updateRecurringTransaction(
        id: row.id,
        ledgerId: ledger,
        type: 'income',
        amount: 12,
        frequency: row.frequency,
        interval: row.interval,
        startDate: today,
      );
      final edited = await read();
      expect(edited.reminderDays, 365);
      expect(edited.executionMode, 'confirm');
      expect(await act(row, 'confirm_occurrence', 0), isFalse);
      await repo.toggleRecurringTransaction(row.id, false);
      expect(await act(edited, 'confirm_occurrence', 0), isFalse);
      expect(await act(await read(), 'confirm_occurrence', 0), isFalse);
      expect(await repo.getTransactionsByLedger(ledger), isEmpty);
    });

    test('confirmation notice uses the actual account currency', () async {
      final account = await repo.createAccount(
          ledgerId: ledger, name: 'FX wallet', currency: 'USD');
      final row = await create('confirm', account: account);
      expect(await act(row, 'confirm_occurrence', 0, amount: 10), isTrue);
      final posted = await read();
      expect(posted.postedNoticeAmount, 10);
      expect(posted.postedNoticeCurrency, 'USD');
    });

    test('moving a rule does not move its last receipt to another ledger',
        () async {
      final row = await create('confirm');
      expect(await act(row, 'confirm_occurrence', 0), isTrue);
      expect((await read()).postedNoticeAt, today);
      final other = await repo.createLedger(name: 'Other', currency: 'CNY');
      await repo.updateRecurringTransaction(
        id: row.id,
        ledgerId: other,
        type: row.type,
        amount: row.amount,
        frequency: row.frequency,
        interval: row.interval,
        startDate: today,
      );
      expect((await read()).postedNoticeAt, isNull);
      expect((await repo.getTransactionsByLedger(ledger)).single.amount, 83);
      expect(await repo.getTransactionsByLedger(other), isEmpty);
    });

    test('no posting after Cloud takeover or for a missing account', () async {
      final row = await create('confirm', account: 404);
      expect(await act(row, 'confirm_occurrence', 0), isFalse);
      final cloud =
          LocalRepository(db, cloudExecutesRecurring: () async => true);
      expect(
          await cloud.resolveRecurringOccurrence(
              rule: row, scheduledDate: today, action: 'skip_occurrence'),
          isFalse);
      expect(await read(), row);
    });

    test('portable YAML preserves decisions and never replays a resolved date',
        () async {
      final row = await create('confirm', start: -1, lead: 0);
      expect(await act(row, 'confirm_occurrence', -1), isTrue);
      expect(await act(await read(), 'skip_occurrence', 0), isTrue);
      final yaml = await ConfigExportService.exportToYaml(
          repository: repo,
          portable: true,
          options: const ExportOptions(ai: false, appSettings: false));
      final other = BeeDatabase.forTesting(NativeDatabase.memory());
      addTearDown(other.close);
      final restored = LocalRepository(other);
      await ConfigExportService.importFromYaml(yaml, repository: restored);
      final item = (await restored.getAllRecurringTransactions()).single;
      expect(item.executionMode, 'confirm');
      expect(item.reminderDays, 0);
      expect(item.notifyAfter, isTrue);
      expect(item.lastGeneratedDate, day(-1));
      expect(item.lastSkippedDate, today);
      expect(next(item), day(1));
      expect(
          await RecurringTransactionService(restored)
              .generatePendingTransactions(now: day(1)),
          isEmpty);
    });
  });
}
