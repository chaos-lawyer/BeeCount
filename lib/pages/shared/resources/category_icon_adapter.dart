import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../services/data/category_service.dart';
import '../../../services/custom_icon_service.dart';
import '../../../data/db.dart';
import '../../../data/models/category_icon.dart';
import '../../../providers/theme_providers.dart';

/// 与线框图标共用精确名称建议，已有图标和自定义图片优先。
IconData getCategoryIconData({Category? category, String? categoryName}) =>
    CategoryService.getCategoryIcon(category?.icon,
        categoryName: category?.iconType == 'custom'
            ? null
            : category?.name ?? categoryName);

/// 分类图标组件
/// 支持 Material Icons 和自定义图片
class CategoryIconWidget extends ConsumerWidget {
  final Category? category;
  final String? categoryName;
  final double size;
  final Color? color;
  final Color? backgroundColor;
  final bool showBackground;
  final Widget? fallback;
  final bool circular; // 是否使用完全圆形（50%圆角），默认为微圆角（20%）

  const CategoryIconWidget({
    super.key,
    this.category,
    this.categoryName,
    this.size = 24,
    this.color,
    this.backgroundColor,
    this.showBackground = false,
    this.fallback,
    this.circular = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primaryColor = ref.watch(displaySkinPrimaryColorProvider);
    final iconColor = color ?? primaryColor;

    // 检查是否有自定义图标
    if (category != null &&
        category!.iconType == 'custom' &&
        category!.customIconPath != null) {
      return _buildCustomIcon(category!.customIconPath!, iconColor);
    }

    // 使用 Material Icon
    final iconData =
        getCategoryIconData(category: category, categoryName: categoryName);

    if (showBackground) {
      return Container(
        width: size * 1.5,
        height: size * 1.5,
        decoration: BoxDecoration(
          color: backgroundColor ?? iconColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(size * 0.375),
        ),
        child: Center(
          child: Icon(iconData, size: size, color: iconColor),
        ),
      );
    }

    return Icon(iconData, size: size, color: iconColor);
  }

  Widget _buildCustomIcon(String path, Color fallbackColor) {
    Widget wrap(String absolutePath) {
      final file = File(absolutePath);

      // 图标本身 - 不做圆角裁剪，但填满1:1区域
      final iconWidget = Image.file(
        file,
        width: size,
        height: size,
        fit: BoxFit.cover, // 填满整个区域，保持1:1比例
        errorBuilder: (_, __, ___) =>
            fallback ??
            Icon(
              Icons.category,
              size: size,
              color: fallbackColor,
            ),
      );

      if (showBackground) {
        // circular 参数只影响背景容器的形状
        final backgroundRadius = circular ? size * 0.75 : size * 0.375;
        return Container(
          width: size * 1.5,
          height: size * 1.5,
          decoration: BoxDecoration(
            color: backgroundColor ?? fallbackColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(backgroundRadius),
          ),
          child: Center(child: iconWidget),
        );
      }

      return iconWidget;
    }

    // Local-First: once custom_icons directory is cached in memory, render
    // synchronously without creating a new Future on every rebuild (no flicker).
    final syncPath = CustomIconService.resolveIconPathSync(path);
    if (syncPath != null) return wrap(syncPath);

    return FutureBuilder<String>(
      future: CustomIconService().resolveIconPath(path),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return fallback ??
              Icon(
                Icons.category,
                size: size,
                color: fallbackColor,
              );
        }
        return wrap(snapshot.data!);
      },
    );
  }
}

/// 从 Category 创建 CategoryIconData
CategoryIconData getCategoryIconDataFromCategory(Category category) {
  return CategoryIconData.fromCategory(category);
}
