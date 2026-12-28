import '../../../report/share/bindings/share_card_controls.dart';
import 'package:beecount_business_ui/support.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../log_center_page.dart';
import '../../../shared/branding/bee_artwork.dart';
import '../../../../dev/component_gallery/component_gallery_page.dart';
import '../../support/bindings/support_frame.dart';
import '../../support/bindings/support_platform.dart';

class SupportAboutControls extends ConsumerStatefulWidget {
  const SupportAboutControls({super.key});
  @override
  ConsumerState<SupportAboutControls> createState() =>
      _SupportAboutControlsState();
}

class _SupportAboutControlsState extends ConsumerState<SupportAboutControls> {
  String? version;
  bool versionFailed = false;
  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final value = await ref.read(supportPlatformProvider).version();
      if (mounted) setState(() => version = value);
    } catch (_) {
      if (mounted) setState(() => versionFailed = true);
    }
  }

  void _page(Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context),
        primary = ref.watch(displaySkinPrimaryColorProvider);

    return SupportFrame(
        title: l.aboutPageTitle,
        subtitle: l.aboutPageSubtitle,
        body: BeePageBody(eager: true, children: [
          BeeSupportBrand(
              logo: BeeIcon(color: primary, size: 80),
              title: l.appName,
              version: version ??
                  (versionFailed ? l.commonError : l.aboutPageLoadingVersion),
              onStory: () {},
              description: l.v4SharePosterOpenSourceBody,
              tag: '${l.appPromoTagOpenSource} · ${l.appPromoTagFree}',
              recommendLabel: l.v4SharePosterRecommend,
              onRecommend: () => showDialog<void>(
                  context: context,
                  builder: (_) => const ShareCardDialog(type: 'app')),
              socials: const []),
          BeeSupportActions(actions: [
            BeeSupportAction(
                key: const ValueKey('support-logs'),
                title: l.logCenterTitle,
                subtitle: l.logCenterSubtitle,
                leading: const BeeLineIcon('Bug'),
                onTap: () => _page(const LogCenterPage())),
          ]),
          if (kDebugMode)
            BeeSupportActions(actions: [
              BeeSupportAction(
                  key: const ValueKey('support-gallery'),
                  title: 'V4 组件验收',
                  subtitle: '基础组件与业务组件 · 仅调试版',
                  leading: const BeeLineIcon('PanelsTopLeft'),
                  onTap: () => _page(const ComponentGalleryPage()))
            ]),
        ]));
  }
}
