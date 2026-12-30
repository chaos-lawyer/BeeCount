import 'dart:io';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../providers/avatar_providers.dart';
import '../../../providers/theme_providers.dart';
import '../../../skins/premium_skins.dart';
import '../../../styles/header_skins.dart';
import '../../../styles/tokens.dart';
import '../appearance/skin_animation_scope.dart';
import '../widgets/feature_dot.dart';

/// The ledger’s floating navigation bar, also used for a read-only skin trial.
class LedgerTabBar extends ConsumerWidget {
  final int currentIndex;
  final bool rail;
  final Color primaryColor;
  final bool isDark;
  final double bottomPadding;
  final AppLocalizations l10n;
  final bool previewPaidSkin;
  final HeaderSkin? skin;
  final GlobalKey? centerButtonKey;
  final ValueChanged<int>? onTabTap;
  final VoidCallback? onCenterTap;
  final GestureLongPressStartCallback? onCenterLongPressStart;
  final GestureLongPressMoveUpdateCallback? onCenterLongPressMoveUpdate;
  final GestureLongPressEndCallback? onCenterLongPressEnd;
  final VoidCallback? onCenterCancel;

  const LedgerTabBar({
    super.key,
    required this.currentIndex,
    this.rail = false,
    required this.primaryColor,
    required this.isDark,
    required this.bottomPadding,
    required this.l10n,
    this.previewPaidSkin = false,
    this.skin,
    this.centerButtonKey,
    this.onTabTap,
    this.onCenterTap,
    this.onCenterLongPressStart,
    this.onCenterLongPressMoveUpdate,
    this.onCenterLongPressEnd,
    this.onCenterCancel,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runtime = ref.watch(premiumSkinsProvider);
    final colors = Theme.of(context).colorScheme;
    final fallback = BeeTokens.tabBarBackground(context).withValues(alpha: 1);
    final active = previewPaidSkin ||
        (runtime.active && ref.watch(headerSkinsEnabledProvider));
    final avatarPath = ref.watch(avatarPathProvider).asData?.value;
    // Illustrated skins retain their artwork and the matching capsule.
    if (rail ||
        (Theme.of(context).platform == TargetPlatform.android &&
            !active &&
            skin?.tabBarBuilder == null)) {
      final navigation = [
        _buildTabItem(0, Icons.receipt_long_outlined, Icons.receipt_long,
            l10n.tabHome, colors.onSurfaceVariant,
            modern: true),
        _buildTabItem(
            2,
            Icons.account_balance_wallet_outlined,
            Icons.account_balance_wallet,
            l10n.tabAssets,
            colors.onSurfaceVariant,
            modern: true),
        _buildCenterTabItem(colors.onSurfaceVariant, modern: true),
        _buildTabItem(1, Icons.pie_chart_outline_rounded,
            Icons.pie_chart_rounded, l10n.tabInsights, colors.onSurfaceVariant,
            modern: true),
        _buildTabItem(3, Icons.person_outline_rounded, Icons.person_rounded,
            l10n.tabMine, colors.onSurfaceVariant,
            modern: true, dotAnchor: 'tab_mine', avatarPath: avatarPath),
      ];
      final line = BorderSide(color: colors.outlineVariant, width: .75);
      return DecoratedBox(
        decoration: BoxDecoration(
          color: fallback,
          border: rail ? BorderDirectional(end: line) : Border(top: line),
        ),
        child: SafeArea(
          top: rail,
          bottom: rail,
          child: rail
              ? Center(
                  child: SizedBox(
                      width: 82,
                      height: 410,
                      child: Column(children: navigation)))
              : Padding(
                  padding: EdgeInsets.only(bottom: bottomPadding),
                  child:
                      SizedBox(height: 66, child: Row(children: navigation))),
        ),
      );
    }
    final bgColor = active
        ? Color.lerp(colors.surface, colors.primary, isDark ? .13 : .075)!
            .withValues(alpha: .96 + BeeCardTheme.of(context).surface.a * .04)
        : fallback;
    final artwork = active ? runtime.navigationArtwork(context) : null;
    final inactiveColor = isDark ? Colors.white70 : Colors.black54;

    const barHeight = 56.0;

    return SizedBox(
      height: barHeight + bottomPadding + 12, // 12dp 浮动间距
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: bottomPadding + 12,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(28),
            boxShadow: BeeTokens.tabBarShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: RepaintBoundary(
                child: Stack(
              children: [
                if (artwork != null)
                  Positioned.fill(child: IgnorePointer(child: artwork)),
                // 皮肤的悬浮 tab 装饰层(垫在图标之下,不影响点按)
                if (skin?.tabBarBuilder != null)
                  Positioned.fill(
                      child: IgnorePointer(
                          child: SkinAnimationScope(
                              child:
                                  skin!.tabBarBuilder!(primaryColor, isDark)))),
                Row(
                  children: [
                    _buildTabItem(0, Icons.receipt_long_outlined,
                        Icons.receipt_long, l10n.tabHome, inactiveColor),
                    _buildTabItem(
                        2,
                        Icons.account_balance_wallet_outlined,
                        Icons.account_balance_wallet,
                        l10n.tabAssets,
                        inactiveColor),
                    _buildCenterTabItem(inactiveColor),
                    _buildTabItem(
                        1,
                        Icons.pie_chart_outline_rounded,
                        Icons.pie_chart_rounded,
                        l10n.tabInsights,
                        inactiveColor),
                    _buildTabItem(3, Icons.person_outline_rounded,
                        Icons.person_rounded, l10n.tabMine, inactiveColor,
                        dotAnchor: 'tab_mine', avatarPath: avatarPath),
                  ],
                ),
              ],
            )),
          ),
        ),
      ),
    );
  }

  EdgeInsets get _tabPadding => EdgeInsets.symmetric(
      horizontal: (l10n.localeName == 'ru' || l10n.localeName == 'it') ? 4 : 18,
      vertical: 6);

  Widget _buildTabItem(int index, IconData icon, IconData activeIcon,
      String label, Color inactiveColor,
      {String? dotAnchor, String? avatarPath, bool modern = false}) {
    final selected = index == currentIndex;
    final target = selected ? 1.0 : 0.0;
    final size = index == 3 ? 24.0 : 22.0;
    final avatar = avatarPath == null ? null : FileImage(File(avatarPath));

    return Expanded(
      child: Semantics(
        selected: selected,
        child: Material(
          type: MaterialType.transparency,
          child: _TabInk(
            modern: modern,
            onTap: onTabTap == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onTabTap!(index);
                  },
            builder: (context, press) => Center(
              child: Builder(
                  builder: (context) => TweenAnimationBuilder<double>(
                        duration:
                            BeeMotion.duration(context, BeeMotion.standard),
                        curve: BeeMotion.curve,
                        tween: Tween(begin: target, end: target),
                        builder: (context, t, _) {
                          final color = Color.lerp(
                              inactiveColor,
                              modern
                                  ? Theme.of(context).colorScheme.onSurface
                                  : primaryColor,
                              t)!;
                          final glyph = avatar != null
                              ? Container(
                                  width: size,
                                  height: size,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color:
                                            primaryColor.withValues(alpha: t),
                                        width: 1.5),
                                    image: DecorationImage(
                                        image: avatar, fit: BoxFit.cover),
                                  ))
                              : Stack(children: [
                                  if (t < 1)
                                    Icon(icon,
                                        size: size,
                                        color: color.withValues(
                                            alpha: color.a * (1 - t))),
                                  if (t > 0)
                                    Icon(activeIcon,
                                        size: size,
                                        color: color.withValues(
                                            alpha: color.a * t)),
                                ]);
                          if (modern) {
                            final colors = Theme.of(context).colorScheme;
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 54,
                                  height: 30,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: Color.alphaBlend(
                                        colors.onSurface
                                            .withValues(alpha: .10 * press),
                                        colors.primaryContainer
                                            .withValues(alpha: t)),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: dotAnchor == null
                                      ? glyph
                                      : FeatureDot(
                                          anchor: dotAnchor,
                                          offset: const Offset(-2, -1),
                                          child: glyph),
                                ),
                                const SizedBox(height: 2),
                                Text(label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 12,
                                        height: 1.2,
                                        color: color,
                                        fontWeight: FontWeight.lerp(
                                            FontWeight.w500,
                                            FontWeight.w700,
                                            t))),
                              ],
                            );
                          }
                          return Container(
                            padding: _tabPadding,
                            decoration: BoxDecoration(
                              color: primaryColor.withValues(alpha: 0.12 * t),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (dotAnchor == null)
                                    glyph
                                  else
                                    FeatureDot(
                                      anchor: dotAnchor,
                                      offset: const Offset(-2, 0),
                                      child: glyph,
                                    ),
                                  const SizedBox(height: 1),
                                  Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    softWrap: false,
                                    textScaler: TextScaler.noScaling,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: color,
                                      fontWeight: FontWeight.lerp(
                                          FontWeight.w400, FontWeight.w600, t),
                                    ),
                                  ),
                                ]),
                          );
                        },
                      )),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCenterTabItem(Color inactiveColor, {bool modern = false}) {
    return Expanded(
      child: Material(
        type: MaterialType.transparency,
        child: _TabInk(
          modern: modern,
          onTap: onCenterTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onCenterTap!();
                },
          builder: (context, press) => Listener(
            onPointerCancel: (_) => onCenterCancel?.call(),
            child: GestureDetector(
              key: centerButtonKey,
              behavior: HitTestBehavior.opaque,
              onLongPressStart: onCenterLongPressStart == null
                  ? null
                  : (details) {
                      HapticFeedback.mediumImpact();
                      onCenterLongPressStart!(details);
                    },
              onLongPressMoveUpdate: onCenterLongPressMoveUpdate,
              onLongPressEnd: onCenterLongPressEnd,
              child: Center(
                child: modern
                    ? Semantics(
                        button: true,
                        label: l10n.tabRecord,
                        child: Container(
                          width: 58,
                          height: 51,
                          decoration: BoxDecoration(
                            color: Color.alphaBlend(
                                Theme.of(context)
                                    .colorScheme
                                    .onPrimary
                                    .withValues(alpha: .10 * press),
                                primaryColor),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Builder(
                              builder: (context) => Icon(Icons.add,
                                  size: 29,
                                  color:
                                      Theme.of(context).colorScheme.onPrimary)),
                        ),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_circle_outline,
                              color: inactiveColor, size: 22),
                          const SizedBox(height: 1),
                          Text(
                            l10n.tabRecord,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            softWrap: false,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontSize: 10,
                              color: inactiveColor,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keep the entire destination interactive. On Android, only the existing
/// indicator takes a press tint. InkWell still owns activation, focus and hover.
class _TabInk extends StatefulWidget {
  const _TabInk(
      {required this.modern, required this.onTap, required this.builder});

  final bool modern;
  final VoidCallback? onTap;
  final Widget Function(BuildContext, double) builder;

  @override
  State<_TabInk> createState() => _TabInkState();
}

class _TabInkState extends State<_TabInk> {
  int? _pointer;

  void _release(PointerEvent event) {
    if (event.pointer == _pointer) setState(() => _pointer = null);
  }

  @override
  Widget build(BuildContext context) {
    final local =
        widget.modern && Theme.of(context).platform == TargetPlatform.android;
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: widget.onTap,
      splashFactory: local ? NoSplash.splashFactory : null,
      highlightColor: local ? Colors.transparent : null,
      child: !local || widget.onTap == null
          ? widget.builder(context, 0)
          : Listener(
              behavior: HitTestBehavior.opaque,
              // InkWell waits for gesture recognition. A pointer down should
              // respond immediately without competing with quick-record drags.
              onPointerDown: (event) {
                if (_pointer == null && event.buttons == kPrimaryButton) {
                  setState(() => _pointer = event.pointer);
                }
              },
              onPointerMove: (event) {
                if (!context.size!.contains(event.localPosition)) {
                  _release(event);
                }
              },
              onPointerUp: _release,
              onPointerCancel: _release,
              child: TweenAnimationBuilder<double>(
                duration: _pointer == null
                    ? BeeMotion.duration(context, BeeMotion.release)
                    : Duration.zero,
                curve: BeeMotion.curve,
                tween: Tween(end: _pointer == null ? 0 : 1),
                builder: (context, press, _) => widget.builder(context, press),
              ),
            ),
    );
  }
}
