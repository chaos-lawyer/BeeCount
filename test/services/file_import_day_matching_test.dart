import 'package:beecount/data/db.dart';
import 'package:beecount/data/repositories/local/local_repository.dart';
import 'package:beecount/data/repositories/transaction_repository.dart';
import 'package:beecount/services/data_import_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repository extends LocalRepository {
  _Repository(super.db);
  bool failNextBatch = false;

  @override
  Future<List<int>> insertTransactionsBatchWithRelations({
    required List<TransactionsCompanion> transactions,
    Map<int, List<int>> tagIdsByIndex = const {},
    Map<int, List<BatchAttachmentData>> attachmentsByIndex = const {},
    bool recordChanges = true,
  }) async {
    if (failNextBatch) {
      failNextBatch = false;
      throw StateError('First batch failed');
    }
    return super.insertTransactionsBatchWithRelations(
        transactions: transactions,
        tagIdsByIndex: tagIdsByIndex,
        attachmentsByIndex: attachmentsByIndex,
        recordChanges: recordChanges);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BeeDatabase db;
  late _Repository repo;
  final service = DataImportService();
  final day = DateTime(2026, 5, 19);
  final late = DateTime(2026, 5, 19, 23, 59, 59);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = BeeDatabase.forTesting(NativeDatabase.memory());
    repo = _Repository(db);
    await db.customStatement(
        "INSERT INTO ledgers (id,name,currency) VALUES (1,'A','CNY'),(2,'B','CNY')");
  });
  tearDown(() => db.close());

  ImportTransaction bill(DateTime time,
          {String type = 'expense',
          double amount = 15,
          String? currency,
          int? category,
          String? account,
          String? destination,
          String? note,
          List<String>? tags,
          String? file}) =>
      ImportTransaction(
          type: type,
          amount: amount,
          happenedAt: time,
          categoryId: category,
          currencyCode: currency,
          accountName: type != 'transfer' ? account : null,
          fromAccountName: type == 'transfer' ? account : null,
          toAccountName: destination,
          note: note,
          tagNames: tags,
          attachments:
              file == null ? null : [ImportAttachment(fileName: file)]);

  Future<ImportResult> importRows(List<ImportTransaction> rows,
          {int ledger = 1,
          bool compare = true,
          void Function(int, int)? progress}) =>
      service.importData(
        repo,
        ledger,
        ImportData(
          accounts: const [
            ImportAccount(name: 'A'),
            ImportAccount(name: 'B'),
            ImportAccount(name: 'C'),
          ],
          transactions: rows,
        ),
        matchRecordedByDay: compare,
        onProgress: progress,
      );

  test('同日首尾匹配，跨午夜一秒、跨账本不匹配，保留原时间', () async {
    final midnight = DateTime(2026, 5, 20);
    await repo.addTransaction(
        ledgerId: 1, type: 'expense', amount: 15, happenedAt: late);
    final result =
        await importRows([bill(day.toUtc()), bill(midnight.toUtc())]);
    expect(result.duplicates, 1);
    expect(result.inserted, 1);
    expect((await repo.getTransactionsByLedger(1)).map((t) => t.happenedAt),
        unorderedEquals([late, midnight]));
    expect((await importRows([bill(day)], ledger: 2)).inserted, 1);
    // Snapshot restores share the import service but keep their own identity.
    expect((await importRows([bill(day)], compare: false)).inserted, 1);
  });

  test('相同明细逐笔消费，重试优先保留新增行的原时间', () async {
    final noon = DateTime(2026, 5, 19, 12);
    await importRows([bill(late)]);
    final rows = [bill(day), bill(late), bill(noon), bill(noon)];
    final first = await importRows(rows);
    expect(first.duplicates, 1);
    expect(first.inserted, 3);
    expect((await repo.getTransactionsByLedger(1)).map((t) => t.happenedAt),
        unorderedEquals([late, day, noon, noon]));
    final steps = <(int, int)>[];
    final retry = await importRows(rows,
        progress: (done, total) => steps.add((done, total)));
    expect(retry.inserted, 0);
    expect(retry.failed, 0);
    expect(retry.duplicates, 4);
    expect(steps.last, (4, 4));
  });

  test('同日多笔明细相同才按时刻择近，日期缺少时刻时按文件顺序匹配', () async {
    final morning = DateTime(2026, 5, 19, 8, 2);
    final evening = DateTime(2026, 5, 19, 20, 1);
    final recorded = DateTime(2026, 5, 19, 20);
    await importRows([bill(recorded), bill(day, note: '仅日期')]);
    final rows = [
      bill(morning),
      bill(evening),
      bill(evening, note: '仅日期'),
      bill(morning, note: '仅日期'),
    ];
    final result = await importRows(rows);
    expect(result.duplicates, 2);
    expect(result.inserted, 2);
    expect((await repo.getTransactionsByLedger(1)).map((t) => t.happenedAt),
        unorderedEquals([recorded, day, morning, morning]));
    expect((await importRows(rows)).duplicates, 4);
  });

  test('金额、币种、类型、分类、账户、备注、标签或附件不同均保留', () async {
    final existing = [
      for (int i = 0; i < 8; i++) bill(day),
      bill(day, tags: ['甲', '乙'], file: 'a.png'),
      bill(day, type: 'transfer', account: 'A', destination: 'B'),
    ];
    expect((await importRows(existing)).inserted, 10);
    final other = [
      bill(late, amount: 15.01),
      bill(late, currency: 'USD'),
      bill(late, type: 'income'),
      bill(late, category: 4),
      bill(late, account: 'A'),
      bill(late, note: '晚餐'),
      bill(late, tags: ['甲']),
      bill(late, file: 'b.png'),
      bill(late, type: 'transfer', account: 'A', destination: 'C'),
      bill(late, type: 'transfer', account: 'C', destination: 'B'),
    ];
    final result = await importRows([
      ...other,
      bill(late, tags: ['乙', '甲'], file: 'a.png'),
      bill(late, type: 'transfer', account: 'A', destination: 'B'),
    ]);
    expect(result.inserted, other.length);
    expect(result.duplicates, 2);
    expect((await importRows(other)).inserted, 0);
  });

  test('批次失败后重试只补失败的 500 条，后续批次不会重复写入', () async {
    final rows = List.generate(501, (i) => bill(day.add(Duration(seconds: i))));
    repo.failNextBatch = true;
    final partial = await importRows(rows);
    expect(partial.failed, 500);
    expect(partial.inserted, 1);
    final retry = await importRows(rows);
    expect(retry.duplicates, 1);
    expect(retry.inserted, 500);
    expect((await repo.getTransactionsByLedger(1)).map((t) => t.happenedAt),
        unorderedEquals(rows.map((r) => r.happenedAt)));
    expect((await importRows(rows)).duplicates, 501);
  });
}
