import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/db.dart';

final ledgerCoverStoreProvider = Provider((ref) => LedgerCoverStore());

final ledgerCoverProvider = FutureProvider.autoDispose.family<File?, Ledger>(
  (ref, ledger) => ref.watch(ledgerCoverStoreProvider).load(ledger),
);

/// Device-only decoration. Keep covers outside Documents, the attachment
/// repository, ledger exports, and synced settings.
class LedgerCoverStore {
  LedgerCoverStore({Future<Directory> Function()? directory})
      : _root = directory ?? _privateRoot;

  static const maxInputBytes = 24 * 1024 * 1024;
  static const maxDimension = 1440;
  static const _maxCoverBytes = 8 * 1024 * 1024;
  static final _digest = RegExp(r'^[a-f0-9]{64}$');
  final Future<Directory> Function() _root;
  Future<void> _pending = Future.value();

  static Future<Directory> _privateRoot() async {
    final support = await getApplicationSupportDirectory();
    // On Android path_provider returns Context.filesDir. Keep these pictures
    // in its private no_backup sibling, even where Auto Backup is enabled.
    final base = Platform.isAndroid && p.basename(support.path) == 'files'
        ? p.join(support.parent.path, 'no_backup')
        : support.path;
    return Directory(p.join(base, 'ledger_covers'));
  }

  Future<Directory> _directory(Ledger ledger) async {
    final root = await _root();
    Directory folder(List<Object?> key) {
      final hash = sha256.convert(utf8.encode(jsonEncode(key)));
      return Directory(p.join(root.path, hash.toString()));
    }

    final local = folder([
      'local',
      ledger.ownerUserId,
      ledger.id,
      ledger.createdAt.microsecondsSinceEpoch
    ]);
    // Initial ledgers may only acquire a UUID on their first full sync.
    final sync = ledger.syncId;
    if (sync == null || sync.trim().isEmpty || sync == ledger.id.toString()) {
      return local;
    }
    final stable = folder(['sync', ledger.ownerUserId, sync]);
    if (!await stable.exists() && await local.exists()) {
      return local.rename(stable.path);
    }
    return stable;
  }

  Future<Uint8List> prepare(XFile input) async {
    final length = await input.length();
    if (length <= 0 || length > maxInputBytes) {
      throw const FormatException('Invalid cover file size');
    }
    final bytes = await input.readAsBytes();
    if (bytes.length != length) {
      throw const FormatException('Cover changed during selection');
    }
    // Flutter decodes the displayed orientation (including EXIF rotation).
    // Encode just the decoded first frame, never copy metadata or source paths.
    final image = await _decode(bytes, resize: true);
    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null || png.lengthInBytes > _maxCoverBytes) {
        throw const FormatException('Could not encode cover');
      }
      return Uint8List.sublistView(png);
    } finally {
      image.dispose();
    }
  }

  static Future<ui.Image> _decode(Uint8List bytes,
      {required bool resize}) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final width = descriptor.width, height = descriptor.height;
      final longest = math.max(width, height);
      if (width <= 0 ||
          height <= 0 ||
          longest > 16384 ||
          width * height > 64000000 ||
          (!resize && longest > maxDimension)) {
        throw const FormatException('Invalid cover dimensions');
      }
      final scale = math.min(1.0, maxDimension / longest);
      codec = await descriptor.instantiateCodec(
        targetWidth: math.max(1, (width * scale).round()),
        targetHeight: math.max(1, (height * scale).round()),
      );
      return (await codec.getNextFrame()).image;
    } on Exception {
      throw const FormatException('Invalid cover image');
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
  }

  // Hash off the UI isolate. A replacement gets a new FileImage cache key,
  // and a damaged file can fall back before it reaches the image renderer.
  static Future<String> _hash(File file) => Isolate.run(
      () async => (await sha256.bind(file.openRead()).single).toString());

  Future<File?> load(Ledger ledger) async {
    try {
      await _pending;
      final dir = await _directory(ledger);
      final marker = File(p.join(dir.path, 'current'));
      if (!await marker.exists() || await marker.length() != 64) return null;
      final id = await marker.readAsString();
      if (!_digest.hasMatch(id)) return null;
      final file = File(p.join(dir.path, '$id.png'));
      if (await file.length() > _maxCoverBytes || await _hash(file) != id) {
        return null;
      }
      return file;
    } on Exception {
      return null;
    }
  }

  Future<void> save(Ledger ledger, Uint8List? bytes) {
    final write = _pending.then((_) => _save(ledger, bytes));
    _pending = write.catchError((Object _) {});
    return write;
  }

  Future<void> _save(Ledger ledger, Uint8List? bytes) async {
    final dir = await _directory(ledger);
    final marker = File(p.join(dir.path, 'current'));
    if (bytes == null) {
      if (!await dir.exists()) return;
      if (await marker.exists()) await marker.delete();
      await _clean(dir);
      return;
    }
    if (bytes.length < 8 ||
        bytes.length > _maxCoverBytes ||
        ByteData.sublistView(bytes).getUint32(0) != 0x89504e47) {
      throw const FormatException('Expected a prepared PNG cover');
    }
    (await _decode(bytes, resize: false)).dispose();
    await dir.create(recursive: true);
    final staged = File(p.join(dir.path, 'cover.tmp'));
    final next = File(p.join(dir.path, 'current.tmp'));
    // Commit with a single same-directory rename. A crash between writes
    // leaves the previous pointer valid. Sweep leftovers after a commit.
    late final String active;
    try {
      await staged.writeAsBytes(bytes, flush: true);
      final id = await _hash(staged);
      active = p.join(dir.path, '$id.png');
      await next.writeAsString(id, flush: true);
      final existed = await File(active).exists();
      final published = await staged.rename(active);
      try {
        await next.rename(marker.path);
      } on FileSystemException {
        if (!existed) await _remove(published);
        rethrow;
      }
    } finally {
      await _remove(staged);
      await _remove(next);
    }
    await _clean(dir, keep: active);
  }

  static Future<void> _remove(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // A best-effort cleanup must not undo a successful commit.
    }
  }

  static Future<void> _clean(Directory dir, {String? keep}) async {
    try {
      await for (final file in dir.list(followLinks: false)) {
        if (file is! File || file.path == keep) continue;
        final name = p.basename(file.path);
        if (name == 'cover.tmp' ||
            name == 'current.tmp' ||
            (p.extension(name) == '.png' &&
                _digest.hasMatch(p.basenameWithoutExtension(name)))) {
          await _remove(file);
        }
      }
    } on FileSystemException {
      // Retry the sweep on the next save or reset.
    }
  }
}
