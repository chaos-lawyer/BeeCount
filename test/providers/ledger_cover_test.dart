import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:beecount/data/db.dart';
import 'package:beecount/providers/ledger_cover.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

Future<Uint8List> _png(int color, {int width = 48, int height = 32}) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(ui.Color(color), ui.BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return Uint8List.sublistView(data!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final first = Ledger(
    id: 3,
    name: '日常',
    currency: 'CNY',
    type: 'personal',
    syncId: '../账本/../../outside',
    createdAt: DateTime(2026),
    myRole: 'owner',
    memberCount: 1,
    isShared: false,
    monthStartDay: 1,
  );
  final second = first.copyWith(syncId: const Value('work'));
  late Directory root;
  late LedgerCoverStore store;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ledger-cover-');
    store = LedgerCoverStore(directory: () async => root);
  });
  tearDown(() => root.delete(recursive: true));

  test('按长边缩小，保留宽高比，不放大小图', () async {
    for (final width in [48, 2400]) {
      final original = await _png(0xffff0000, width: width, height: width ~/ 2);
      final png = await store.prepare(XFile.fromData(original));
      final codec = await ui.instantiateImageCodec(png);
      expect(codec.frameCount, 1);
      final image = (await codec.getNextFrame()).image;
      expect(image.width, width == 48 ? 48 : LedgerCoverStore.maxDimension);
      expect(image.height * 2, image.width);
      image.dispose();
      codec.dispose();
    }
  });

  test('按 EXIF 方向转正并去掉源照片元数据', () async {
    // Synthetic 4×2 JPEG, red left and blue right, orientation 6 (90° CW).
    final jpg = base64Decode(
        '/9j/4QAiRXhpZgAATU0AKgAAAAgAAQESAAMAAAABAAYAAAAAAAD/4AAQSkZJRgAB'
        'AQAAAQABAAD/2wBDAAEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEB'
        'AQICAQECAQEBAgICAgICAgICAQICAgICAgICAgL/2wBDAQEBAQEBAQEBAQECAQEB'
        'AgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIC'
        'AgL/wAARCAACAAQDAREAAhEBAxEB/8QAFAABAAAAAAAAAAAAAAAAAAAACv/EABoQ'
        'AAAHAAAAAAAAAAAAAAAAAAAFBgc3hbb/xAAVAQEBAAAAAAAAAAAAAAAAAAAICv/E'
        'ABsRAAAHAQAAAAAAAAAAAAAAAAAGCAk5hra3/9oADAMBAAIRAxEAPwAor8yuqqPN'
        'k4qkZLjFTNc+gmsIB3uRJQtSwxZH/9k=');
    final png = await store.prepare(XFile.fromData(jpg));
    expect(latin1.decode(png), isNot(contains('Exif')));
    final codec = await ui.instantiateImageCodec(png);
    final image = (await codec.getNextFrame()).image;
    expect([image.width, image.height], [2, 4]);
    final pixels = (await image.toByteData())!;
    expect(pixels.getUint8(0), greaterThan(245));
    expect(pixels.getUint8(26), greaterThan(245));
    image.dispose();
    codec.dispose();
  });

  test('损坏、空文件或过大输入均被拒绝，不留原图', () async {
    for (final input in [
      XFile.fromData(Uint8List(0)),
      XFile.fromData(Uint8List.fromList(utf8.encode('not an image'))),
      XFile.fromData(Uint8List(1), length: LedgerCoverStore.maxInputBytes + 1),
    ]) {
      await expectLater(store.prepare(input), throwsFormatException);
    }
    expect(await root.list().isEmpty, isTrue);
  });

  test('稳定标识不暴露给文件系统，换名或本地编号变化后仍能加载，不串账本', () async {
    final blue = await _png(0xff0000ff), red = await _png(0xffff0000);
    await store.save(first, blue);
    await store.save(second, red);
    final reloaded = LedgerCoverStore(directory: () async => root);
    final file = (await reloaded.load(first.copyWith(id: 8, name: '出行')))!;
    expect(p.isWithin(root.path, file.path), isTrue);
    expect(file.path, isNot(contains('outside')));
    expect(await file.readAsBytes(), blue);
    expect(await (await reloaded.load(second))!.readAsBytes(), red);
    expect(
        await reloaded.load(first.copyWith(ownerUserId: const Value('other'))),
        isNull);
    await reloaded.save(first, null);
    expect(await reloaded.load(first), isNull);
    expect(await file.exists(), isFalse);
    expect(await reloaded.load(second), isNotNull);
  });

  test('本地账本以创建时间隔离复用编号，首次获得同步标识后继承图片', () async {
    final local = first.copyWith(syncId: const Value(null));
    final blue = await _png(0xff0000ff);
    await store.save(local, blue);
    expect(await store.load(local.copyWith(createdAt: DateTime(2027))), isNull);
    expect(await (await store.load(first))!.readAsBytes(), blue);
    expect(await store.load(second), isNull);
  });

  test('短标识相互独立，指针缺失或异常时回退，提交失败不留半成品', () async {
    final a = first.copyWith(syncId: const Value('a'));
    final b = first.copyWith(syncId: const Value('b'));
    final green = await _png(0xff00ff00);
    await store.save(a, green);
    expect(await store.load(b), isNull);
    final image = (await store.load(a))!;
    final marker = File(p.join(image.parent.path, 'current'));
    await marker.writeAsString('../'.padRight(64, 'x'));
    expect(await store.load(a), isNull);
    await marker.delete();
    expect(await store.load(a), isNull);
    await Directory(marker.path).create();
    await expectLater(store.save(a, await _png(0xffff0000)),
        throwsA(isA<FileSystemException>()));
    expect(
        await image.parent
            .list()
            .where((e) => e is File)
            .map((e) => e.path)
            .toList(),
        [image.path]);
  });

  test('保存后刷新 Provider 使用新路径，移除旧图，损坏文件回退默认', () async {
    final container = ProviderContainer(overrides: [
      ledgerCoverStoreProvider.overrideWithValue(store),
    ]);
    addTearDown(container.dispose);
    final provider = ledgerCoverProvider(first);
    expect(await container.read(provider.future), isNull);
    await store.save(first, await _png(0xff00ff00));
    final old = (await container.refresh(provider.future))!;
    final newImage = await _png(0xff0000ff);
    await store.save(first, newImage);
    final replacement = (await container.refresh(provider.future))!;
    expect(replacement.path, isNot(old.path));
    expect(await old.exists(), isFalse);
    expect(await replacement.readAsBytes(), newImage);
    await replacement.writeAsBytes(newImage..last ^= 1);
    expect(await container.refresh(provider.future), isNull);
    await store.save(first, null);
    expect(await replacement.parent.list().isEmpty, isTrue);
  });

  test('写入失败保留原图，后续连写按确认顺序提交且只留一张图片', () async {
    final blue = await _png(0xff0000ff), red = await _png(0xffff0000);
    await store.save(first, blue);
    final old = (await store.load(first))!;
    await expectLater(store.save(first, Uint8List(9)), throwsFormatException);
    final blocker =
        await Directory(p.join(old.parent.path, 'current.tmp')).create();
    await expectLater(
        store.save(first, red), throwsA(isA<FileSystemException>()));
    expect((await store.load(first))?.path, old.path);
    expect(await old.readAsBytes(), blue);
    await blocker.delete();
    await Future.wait([store.save(first, red), store.save(first, blue)]);
    expect(await (await store.load(first))!.readAsBytes(), blue);
    expect(
        await old.parent
            .list()
            .where((file) => file.path.endsWith('.png'))
            .length,
        1);
  });
}
