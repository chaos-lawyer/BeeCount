import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart' show getCrc32;
import 'package:flutter/widgets.dart';

/// Portable account and group icons. Never resolve an arbitrary URL or path.
abstract final class AccountIconValue {
  static const emojiPrefix = 'emoji:';
  static const imagePrefix = 'data:image/png;base64,';
  static const maxFileSize = 5 * 1024 * 1024;
  static const _maxPngSize = 24 * 1024;
  static const _side = 64;
  static const _png = [137, 80, 78, 71, 13, 10, 26, 10];
  // Match the Cloud contract. Future brand keys are stored but never converted
  // into an arbitrary asset path. Rendering only uses the bundled catalog.
  static final _brand = RegExp(r'^[a-z0-9]{1,32}$');
  static final _emoji = RegExp(
      r'^(?:\p{Regional_Indicator}{2}|[#*0-9]\ufe0f?\u20e3|'
      r'\p{Extended_Pictographic}[\ufe0e\ufe0f]?\p{Emoji_Modifier}?'
      r'(?:\u200d\p{Extended_Pictographic}[\ufe0e\ufe0f]?\p{Emoji_Modifier}?)*'
      r'(?:[\u{e0020}-\u{e007e}]+\u{e007f})?)$',
      unicode: true);
  static const _pngChunks = {
    'IHDR',
    'IDAT',
    'IEND',
    'pHYs',
    'sRGB',
    'gAMA',
    'cHRM',
    'sBIT',
    'PLTE',
    'tRNS',
  };
  // Reuse the bytes for Flutter's identity-based MemoryImage cache.
  static final _thumbnails = <String, Uint8List>{};

  static bool isEmoji(String text) =>
      text.isNotEmpty &&
      text.length <= 32 &&
      text.runes.length <= 16 &&
      text.characters.length == 1 &&
      _emoji.hasMatch(text);

  static String? emoji(String? value) {
    if (value == null || !value.startsWith(emojiPrefix)) return null;
    final text = value.substring(emojiPrefix.length);
    return isEmoji(text) ? text : null;
  }

  static bool _starts(Uint8List bytes, List<int> signature, [int offset = 0]) {
    if (bytes.length < signature.length + offset) return false;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[i + offset] != signature[i]) return false;
    }
    return true;
  }

  static bool isSupportedImage(Uint8List bytes) =>
      _starts(bytes, _png) ||
      _starts(bytes, const [0xff, 0xd8, 0xff]) ||
      (_starts(bytes, const [82, 73, 70, 70]) &&
          _starts(bytes, const [87, 69, 66, 80], 8));

  static Uint8List? imageBytes(String? value) {
    if (value == null ||
        !value.startsWith(imagePrefix) ||
        value.length > imagePrefix.length + _maxPngSize * 4 ~/ 3) {
      return null;
    }
    final cached = _thumbnails[value];
    if (cached != null) return cached;
    final encoded = value.substring(imagePrefix.length);
    try {
      final bytes = base64Decode(encoded);
      if (!_starts(bytes, _png) ||
          bytes.length < 45 ||
          bytes.length > _maxPngSize ||
          base64Encode(bytes) != encoded) {
        return null;
      }
      final data = ByteData.sublistView(bytes);
      if (data.getUint32(8) != 13 ||
          data.getUint32(12) != 0x49484452 ||
          data.getUint32(16) != _side ||
          data.getUint32(20) != _side) {
        return null;
      }
      // Reject metadata, animation, corrupt chunks and trailing data.
      var hasImage = false;
      for (var pos = 8; pos + 12 <= bytes.length;) {
        final size = data.getUint32(pos);
        final tag = String.fromCharCodes(bytes, pos + 4, pos + 8);
        final end = pos + 8 + size;
        if (!_pngChunks.contains(tag) ||
            end + 4 > bytes.length ||
            (tag == 'IHDR' && pos != 8) ||
            getCrc32(Uint8List.sublistView(bytes, pos + 4, end)) !=
                data.getUint32(end)) {
          return null;
        }
        pos = end + 4;
        if (tag == 'IDAT' && size > 0) hasImage = true;
        if (tag == 'IEND') {
          if (pos != bytes.length || size != 0 || !hasImage) return null;
          if (_thumbnails.length >= 48) {
            _thumbnails.remove(_thumbnails.keys.first);
          }
          return _thumbnails[value] = bytes.asUnmodifiableView();
        }
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  static String? read(Object? value) =>
      value is String && (value.isEmpty || isValid(value)) ? value : null;

  static bool isValid(String value) =>
      _brand.hasMatch(value) ||
      emoji(value) != null ||
      imageBytes(value) != null;

  /// Decode only the first frame and re-render it on transparent pixels.
  /// This removes metadata and pads rectangular inputs without cropping.
  static Future<String> fromImage(Uint8List bytes) async {
    if (bytes.length > maxFileSize || !isSupportedImage(bytes)) {
      throw const FormatException('Unsupported image');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    ui.Image? source, thumbnail;
    ui.Picture? picture;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final scale = _side / math.max(descriptor.width, descriptor.height);
      final w = math.max(1, (descriptor.width * scale).round());
      final h = math.max(1, (descriptor.height * scale).round());
      codec =
          await descriptor.instantiateCodec(targetWidth: w, targetHeight: h);
      source = (await codec.getNextFrame()).image;
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImageRect(
        source,
        ui.Rect.fromLTWH(
            0, 0, source.width.toDouble(), source.height.toDouble()),
        ui.Rect.fromLTWH(
            (_side - w) / 2, (_side - h) / 2, w.toDouble(), h.toDouble()),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
      picture = recorder.endRecording();
      thumbnail = await picture.toImage(_side, _side);
      final png = await thumbnail.toByteData(format: ui.ImageByteFormat.png);
      if (png == null || png.lengthInBytes > _maxPngSize) {
        throw const FormatException('Invalid thumbnail');
      }
      final value = imagePrefix + base64Encode(Uint8List.sublistView(png));
      if (imageBytes(value) == null) {
        throw const FormatException('Invalid thumbnail');
      }
      return value;
    } finally {
      thumbnail?.dispose();
      picture?.dispose();
      source?.dispose();
      codec?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
  }
}
