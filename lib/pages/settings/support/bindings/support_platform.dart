import 'dart:io' show Platform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

final supportPlatformProvider =
    Provider<SupportPlatform>((ref) => const SupportPlatform());

class SupportPlatform {
  const SupportPlatform();
  bool get isIOS => Platform.isIOS;
  Future<String> version() async =>
      supportVersionLabel(await PackageInfo.fromPlatform());

  Future<void> copy(String text) =>
      Clipboard.setData(ClipboardData(text: text));
  Future<void> openShortcuts() async {
    final uri = Uri.parse('shortcuts://');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }
}

const _ciVersion = String.fromEnvironment('CI_VERSION');

String supportVersionLabel(
  PackageInfo? package, {
  String ciVersion = _ciVersion,
}) {
  var version = ciVersion.trim();
  final packageVersion = package?.version.trim() ?? '';
  if (version.isEmpty && packageVersion.isNotEmpty) {
    version = 'dev-$packageVersion';
  }
  final build = package?.buildNumber.trim() ?? '';
  if (version.isNotEmpty &&
      build.isNotEmpty &&
      version.startsWith('dev-') &&
      !version.endsWith(' ($build)') &&
      !version.endsWith('+$build')) {
    return '$version ($build)';
  }
  return version;
}
