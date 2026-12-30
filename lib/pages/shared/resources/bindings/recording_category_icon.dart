import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../../../../data/db.dart';
import '../../../../services/data/category_service.dart';
import '../category_icon_adapter.dart';
import '../../../category/editor/bindings/category_line_icon_names.dart';

/// A saved preset wins over name suggestions, including an explicit circle.
String categoryPresetKey(String? icon, String? name) {
  final key = icon?.trim();
  if (key != null &&
      key != 'category' &&
      categoryLineIconNames.containsKey(key)) {
    return key;
  }
  return CategoryService.suggestedIcon(name);
}

String categoryLineIcon(String? icon, String? name) =>
    categoryLineIconNames[categoryPresetKey(icon, name)] ?? 'Shapes';

/// Preserve custom images and their original colors.
class RecordingCategoryIcon extends StatelessWidget {
  const RecordingCategoryIcon(
      {super.key, required this.category, this.size = 18, this.color});
  final Category category;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (category.iconType == 'custom') {
      return LayoutBuilder(builder: (context, constraints) {
        // A square icon tile gives both dimensions; inline rows stay at the
        // requested glyph size instead of growing to the row's full height.
        final extent =
            constraints.hasBoundedWidth && constraints.hasBoundedHeight
                ? math.min(constraints.maxWidth, constraints.maxHeight)
                : size;
        return ExcludeSemantics(
            child: ClipRRect(
                borderRadius: BorderRadius.circular(extent * .32),
                child: CategoryIconWidget(
                    category: category,
                    size: extent,
                    color: color,
                    fallback:
                        BeeLineIcon('Shapes', size: size, color: color))));
      });
    }
    return BeeLineIcon(categoryLineIcon(category.icon, category.name),
        size: size, color: color);
  }
}
