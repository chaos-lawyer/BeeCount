import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;

import '../../data/db.dart';
import '../../data/repositories/local/local_repository.dart';

typedef BackupCheck = ({
  int transactions,
  int accounts,
  int receipts,
  List<({String name, int count, int refunds, int reimbursements})> ledgers,
  List<({String name, String currency, int minor})> balances,
  DateTime verifiedAt,
  int missing
});

/// Limit the portable snapshot to accounting data. In particular this never
/// copies sync sessions, credentials, AI conversations or the upload queue.
class LedgerBackup {
  static const _tables = [
    'ledgers',
    'accounts',
    'categories',
    'tags',
    'recurring_transactions',
    'transactions',
    'transaction_tags',
    'transaction_tag_overrides',
    'transaction_attachments',
    'budgets',
    'exchange_rates',
    'exchange_rate_overrides',
    'shared_ledger_accounts',
    'shared_ledger_categories',
    'shared_ledger_tags',
    'legacy_valuation_notices',
  ];
  static const _pageSize = 500;
  static const _manifest = 'backup/manifest.json';

  static Future<Map<String, int>> _balances(BeeDatabase db) async {
    final balances = await LocalRepository(db).getAccountBalancesBatch();
    return {
      for (final e in balances.entries)
        e.key.toString(): (e.value * 100).round()
    };
  }

  static Future<int> _receipts(BeeDatabase db) async {
    final row = await db.customSelect(r'''
      SELECT COUNT(*) AS n FROM transactions r JOIN transactions o
      ON o.sync_id = json_extract(r.financial_details_json, '$.original_transaction_id')
        AND o.ledger_id = r.ledger_id
      WHERE r.type = 'income' AND json_valid(r.financial_details_json)
    ''').getSingle();
    return row.read<int>('n');
  }

  /// Called in the same read transaction as the CSV and configuration.
  static Future<Map<String, Object>> snapshot(
      BeeDatabase db, Directory root) async {
    final target = await Directory(p.join(root.path, 'backup')).create();
    final counts = <String, int>{};
    for (final table in _tables) {
      var count = 0;
      int? cursor;
      while (true) {
        final rows = await db.customSelect(
          'SELECT rowid AS _cursor, * FROM "$table" '
          '${cursor == null ? "" : "WHERE rowid > ?"} ORDER BY rowid LIMIT $_pageSize',
          variables: [if (cursor != null) Variable.withInt(cursor)],
        ).get();
        if (rows.isEmpty) break;
        cursor = rows.last.read<int>('_cursor');
        final data = [
          for (final row in rows) Map.of(row.data)..remove('_cursor')
        ];
        await File(p.join(target.path, '$table-$count.json'))
            .writeAsString(jsonEncode(data));
        count += rows.length;
        if (rows.length < _pageSize) break;
      }
      counts[table] = count;
    }
    return {
      'format': 1,
      'schema': db.schemaVersion,
      'counts': counts,
      'balances': await _balances(db),
      'receipts': await _receipts(db),
    };
  }

  static Future<void> finish(
      Directory root, Map<String, Object> manifest, int missing) async {
    final hashes = <String, String>{};
    await for (final entry in root.list(recursive: true, followLinks: false)) {
      if (entry is! File) continue;
      final key = p.split(p.relative(entry.path, from: root.path)).join('/');
      hashes[key] = (await sha256.bind(entry.openRead()).first).toString();
    }
    await File(p.join(root.path, _manifest)).writeAsString(
      jsonEncode({...manifest, 'sha256': hashes, 'missing': missing}),
    );
  }

  /// Only reads archive members. No archive paths or SQL are executed and
  /// the destination is always a fresh disposable SQLite database.
  static Future<BackupCheck> verify(File zip, Directory temporary) async {
    final scratch = await temporary.createTemp('beecount-restore-');
    try {
      final input = zip.path;
      final path = p.join(scratch.path, 'check.sqlite');
      return await Isolate.run(() => _restore(input, path));
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  static Future<BackupCheck> _restore(String input, String path) async {
    final db = BeeDatabase.forTesting(NativeDatabase(File(path)));
    final stream = InputFileStream(input);
    try {
      final archive = ZipDecoder().decodeBuffer(stream);
      final files = {for (final entry in archive.files) entry.name: entry};
      void check(bool valid) {
        if (!valid) throw const FormatException('Backup verification failed');
      }

      check(
          files.length == archive.files.length && files.containsKey(_manifest));
      final manifest =
          jsonDecode(utf8.decode(files.remove(_manifest)!.content as List<int>))
              as Map;
      // v43 added only optional or defaulted recurring columns. Keep backups
      // made by the previous app verifiable without accepting unknown schemas.
      final legacyRules = manifest['schema'] == 42 && db.schemaVersion == 43;
      check(manifest['format'] == 1 &&
          (manifest['schema'] == db.schemaVersion || legacyRules));
      final hashes = manifest['sha256'] as Map;
      check(hashes.length == files.length);
      List<int> read(String key) {
        final file = files.remove(key)!;
        final bytes = file.content as List<int>;
        file.clear();
        check(sha256.convert(bytes).toString() == hashes[key]);
        return bytes;
      }

      final counts = manifest['counts'] as Map;
      await db.transaction(() async {
        for (final table in _tables) {
          final columns = db.allTables
              .firstWhere((t) => t.actualTableName == table)
              .$columns
              .map((c) => c.$name)
              .toList();
          if (legacyRules && table == 'recurring_transactions') {
            columns.removeWhere(const {
              'execution_mode',
              'reminder_days',
              'notify_after',
              'posted_notice_at',
              'posted_notice_amount',
              'posted_notice_currency',
              'last_skipped_date',
            }.contains);
          }
          final names = columns.map((name) => '"$name"').join(',');
          final sql =
              'INSERT INTO "$table" ($names) VALUES (${List.filled(columns.length, "?").join(",")})';
          final count = counts[table] as int;
          for (var offset = 0; offset < count; offset += _pageSize) {
            final rows =
                jsonDecode(utf8.decode(read('backup/$table-$offset.json')))
                    as List;
            check(rows.isNotEmpty && rows.length <= _pageSize);
            await db.batch((batch) {
              for (final row in rows.cast<Map>()) {
                check(columns.every(row.containsKey));
                batch.customStatement(
                    sql, [for (final key in columns) row[key]]);
              }
            });
          }
          final actual = await db
              .customSelect('SELECT COUNT(*) n FROM "$table"')
              .getSingle();
          check(actual.read<int>('n') == count);
        }
      });
      for (final key in files.keys.toList()) {
        read(key);
      }
      final integrity =
          await db.customSelect('PRAGMA integrity_check').getSingle();
      check(integrity.data.values.single == 'ok');
      final balances = await _balances(db);
      final expected = manifest['balances'] as Map;
      check(balances.length == expected.length &&
          balances.entries.every((e) => expected[e.key] == e.value));
      final receipts = await _receipts(db);
      check(receipts == manifest['receipts']);
      final ledgers = await db.customSelect(r'''
        SELECT l.name, COUNT(t.id) AS n,
          COUNT(CASE WHEN json_extract(t.financial_details_json, '$.settlement_kind')='refund' THEN 1 END) AS refunds,
          COUNT(CASE WHEN json_extract(t.financial_details_json, '$.settlement_kind')='reimbursement_receipt' THEN 1 END) AS reimbursements
        FROM ledgers l LEFT JOIN transactions t ON t.ledger_id=l.id GROUP BY l.id ORDER BY l.id
      ''').get();
      final report = [
        for (final row in ledgers)
          (
            name: row.read<String>('name'),
            count: row.read<int>('n'),
            refunds: row.read<int>('refunds'),
            reimbursements: row.read<int>('reimbursements')
          )
      ];
      // A dangling receipt or a transaction without a ledger is not a
      // successful trial restore, even when the bytes match the source.
      check(
          report.fold<int>(0, (n, r) => n + r.count) == counts['transactions']);
      check(report.fold<int>(0, (n, r) => n + r.refunds + r.reimbursements) ==
          receipts);
      final accounts = await db.select(db.accounts).get();
      return (
        verifiedAt: DateTime.now(),
        ledgers: report,
        balances: [
          for (final a in accounts)
            (
              name: a.name,
              currency: a.currency,
              minor: balances[a.id.toString()]!
            )
        ],
        transactions: counts['transactions'] as int,
        accounts: balances.length,
        receipts: receipts,
        missing: manifest['missing'] as int
      );
    } finally {
      await db.close();
      await stream.close();
    }
  }
}
