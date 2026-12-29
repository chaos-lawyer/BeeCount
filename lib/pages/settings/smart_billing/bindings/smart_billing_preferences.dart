import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers/attachment_settings_providers.dart';
import '../../../../providers/gallery_billing_preferences.dart';
import '../../../../providers/smart_billing_providers.dart';
import '../../../../providers/voice_billing_providers.dart';
import 'smart_billing_dialogs.dart';
import 'smart_billing_entries.dart';

class SmartBillingPreferences extends ConsumerStatefulWidget {
  const SmartBillingPreferences({super.key});
  @override
  ConsumerState<SmartBillingPreferences> createState() =>
      _SmartBillingPreferencesState();
}

class _SmartBillingPreferencesState
    extends ConsumerState<SmartBillingPreferences> {
  int? dragValue;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context),
        gallery = ref.watch(galleryBillingPreferencesProvider),
        original = ref.watch(attachmentKeepOriginalProvider),
        settings = ref.watch(voiceBillingSettingsProvider),
        auto = settings.triggerMode == VoiceTriggerMode.auto,
        ms = dragValue ?? settings.silenceTimeoutMs;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      smartBillingGroupHeader(context, l.smartBillingGroupPreferences),
      smartBillingCard(context, [
        BeeToggleRow(
            title: l.smartBillingAutoTags,
            leading: const BeeLineIcon('Tags', size: 20),
            value: ref.watch(smartBillingAutoTagsProvider),
            onChanged: (v) =>
                ref.read(smartBillingAutoTagsProvider.notifier).state = v),
        BeeToggleRow(
            title: l.smartBillingAutoAttachment,
            leading: const BeeLineIcon('Paperclip', size: 20),
            value: ref.watch(smartBillingAutoAttachmentProvider),
            onChanged: (v) => ref
                .read(smartBillingAutoAttachmentProvider.notifier)
                .state = v),
        BeeToggleRow(
            title: l.attachmentKeepOriginal,
            subtitle: l.attachmentKeepOriginalDesc,
            leading: const BeeLineIcon('Image', size: 20),
            value: original.valueOrNull ?? false,
            onChanged: !original.hasValue
                ? null
                : (v) async {
                    try {
                      await ref
                          .read(attachmentKeepOriginalProvider.notifier)
                          .setEnabled(v);
                    } catch (_) {
                      if (context.mounted) {
                        showBeeToast(context, l.commonError,
                            tone: BeeTone.error);
                      }
                    }
                  }),
        BeeToggleRow(
            title: l.galleryBatchTitle,
            leading: const BeeLineIcon('Images', size: 20),
            value: gallery.valueOrNull ?? false,
            onChanged: gallery.hasValue
                ? ref
                    .read(galleryBillingPreferencesProvider.notifier)
                    .setEnabled
                : null),
        BeeMenuRow(
            title: l.smartBillingVoiceTrigger,
            inlineValue: SmartBillingValue(
                auto ? l.voiceTriggerModeAuto : l.voiceTriggerModeHold),
            leading: const BeeLineIcon('Mic', size: 20),
            onTap: () =>
                SmartBillingDialogs.voice(context, ref, settings.triggerMode)),
        if (auto)
          Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: BeeSliderField(
                  label: l.smartBillingVoiceSilenceTimeout,
                  valueLabel: l.smartBillingVoiceSilenceTimeoutValue(
                      (ms / 1000).toStringAsFixed(1)),
                  value: ms.toDouble(),
                  min: VoiceBillingSettings.minSilenceTimeoutMs.toDouble(),
                  max: VoiceBillingSettings.maxSilenceTimeoutMs.toDouble(),
                  divisions: (VoiceBillingSettings.maxSilenceTimeoutMs -
                          VoiceBillingSettings.minSilenceTimeoutMs) ~/
                      100,
                  onChanged: (value) =>
                      setState(() => dragValue = value.round()),
                  onChangeEnd: (value) async {
                    setState(() => dragValue = null);
                    await ref
                        .read(voiceBillingSettingsProvider.notifier)
                        .setSilenceTimeoutMs(value.round());
                  }))
      ])
    ]);
  }
}
