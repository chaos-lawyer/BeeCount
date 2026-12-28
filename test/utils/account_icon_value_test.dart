import 'dart:convert';
import 'dart:ui' as ui;

import 'package:beecount/utils/account_icon_value.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('内置图标、复合 Emoji 与图片值分开验证', () {
    expect(AccountIconValue.isValid('gift'), isTrue);
    for (final emoji in [
      '🍜',
      '1️⃣',
      '🏳️‍🌈',
      '🇨🇳',
      '👩🏽‍💻',
      '👨‍👩‍👧‍👧'
    ]) {
      expect(AccountIconValue.isValid('emoji:$emoji'), isTrue, reason: emoji);
    }
    for (final raw in [
      'emoji:',
      'emoji:1',
      'emoji:a',
      'emoji:🍉🍏',
      'emoji:🇨',
      'emoji:👨‍👩‍👧‍👧‍👨‍👩‍👧‍👧‍👧',
      'data:image/svg+xml;base64,dGVzdA==',
      'https://example.invalid/path',
      'file:///tmp/a.png',
      'data:image/png;base64,broken',
    ]) {
      expect(AccountIconValue.isValid(raw), isFalse);
    }
  });

  test('重绘长方形 PNG 为透明居中单帧 64×64 图片，拒绝损坏和超限数据', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xffff0000), ui.BlendMode.src);
    final picture = recorder.endRecording();
    final source = await picture.toImage(160, 80);
    final original = Uint8List.sublistView(
        (await source.toByteData(format: ui.ImageByteFormat.png))!);
    source.dispose();
    picture.dispose();
    expect(
        AccountIconValue.imageBytes(
            AccountIconValue.imagePrefix + base64Encode(original)),
        isNull);
    final value = await AccountIconValue.fromImage(original);
    final png = AccountIconValue.imageBytes(value)!;
    expect(png.length, lessThanOrEqualTo(24 * 1024));
    final decoded = await ui.instantiateImageCodec(png);
    expect(decoded.frameCount, 1);
    final image = (await decoded.getNextFrame()).image;
    expect([image.width, image.height], [64, 64]);
    final rgba = (await image.toByteData())!;
    expect(rgba.getUint32(0), 0);
    expect(rgba.getUint8(4 * 64 * 16 + 3), 255);
    expect(rgba.getUint32(4 * 64 * 48), 0);
    image.dispose();
    decoded.dispose();

    final bad = Uint8List.fromList(png);
    bad[bad.length - 1] ^= 1;
    expect(
        AccountIconValue.imageBytes(
            AccountIconValue.imagePrefix + base64Encode(bad)),
        isNull);
    final huge = Uint8List(AccountIconValue.maxFileSize + 1)
      ..setAll(0, original);
    await expectLater(AccountIconValue.fromImage(huge), throwsFormatException);
    await expectLater(
        AccountIconValue.fromImage(Uint8List.fromList(utf8.encode('<svg/>'))),
        throwsFormatException);
  });

  test('从本地 WebP 生成内嵌 PNG 缩略图', () async {
    final data = await rootBundle.load('assets/icons/account_brands/gift.webp');
    final value = await AccountIconValue.fromImage(Uint8List.sublistView(data));
    expect(AccountIconValue.imageBytes(value), isNotNull);
  });
}
