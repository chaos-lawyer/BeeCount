import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../services/platform/screenshot_monitor_service.dart';
import '../../../automation/android/bindings/page_rules_channel.dart';

enum BillingAutomationStatus { enabled, disabled, missingPermission }

/// 只读取包含用户授权的总开关和无障碍连接状态，避开详情页的规则和临时样本。
final pageRulesStatusProvider =
    FutureProvider.autoDispose<BillingAutomationStatus>((ref) async {
  final status = await PageRulesChannel.status();
  if (!status.enabled) return BillingAutomationStatus.disabled;
  return status.connected
      ? BillingAutomationStatus.enabled
      : BillingAutomationStatus.missingPermission;
});

/// 与 Android 截图记账设置页使用同一持久化开关，不创建监听器或请求权限。
final screenshotBillingStatusProvider =
    FutureProvider.autoDispose<BillingAutomationStatus>((ref) async {
  return await ScreenshotMonitorService.readEnabled()
      ? BillingAutomationStatus.enabled
      : BillingAutomationStatus.disabled;
});
