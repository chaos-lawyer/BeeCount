import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final recordingClockProvider =
    Provider<DateTime Function()>((_) => DateTime.now);

/// Capture the local wall clock on tap, even if the list was opened hours ago.
DateTime recordingTimeForDay(WidgetRef ref, DateTime? day) {
  final now = ref.read(recordingClockProvider)();
  final date = day ?? now;
  return DateTime(
      date.year, date.month, date.day, now.hour, now.minute, now.second);
}

/// One local-day clock shared by visible groups, including after app resume.
final localDayProvider = Provider.autoDispose<DateTime>((ref) {
  final now = DateTime.now();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(tomorrow.difference(now), ref.invalidateSelf);
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onCancel(timer.cancel);
  ref.onResume(ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  ref.onDispose(lifecycle.dispose);
  return DateTime(now.year, now.month, now.day);
});
