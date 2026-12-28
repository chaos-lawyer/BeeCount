import 'package:flutter/material.dart';
import 'package:beecount_ui/beecount_ui.dart';

class BeeDetailItem {
  const BeeDetailItem(
      {required this.label, required Widget this.value, this.icon, this.onTap});

  /// Action rows have no value. The list supplies their only navigation icon.
  const BeeDetailItem.action({required this.label, required this.onTap})
      : value = null,
        icon = null;

  final String label;
  final Widget? value;
  final Widget? icon;
  final VoidCallback? onTap;
}

class BeeDetailList extends StatelessWidget {
  const BeeDetailList({super.key, required this.items});
  final List<BeeDetailItem> items;

  Widget _content(BuildContext context, BeeDetailItem item) {
    final label = Text(item.label,
        style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor));
    if (item.value == null) return label;
    return LayoutBuilder(builder: (context, box) {
      final measure = TextPainter(
        text: TextSpan(text: item.label, style: label.style),
        textScaler: MediaQuery.textScalerOf(context),
        textDirection: Directionality.of(context),
      )..layout();
      final width = measure.width.ceilToDouble().clamp(60.0, double.infinity);
      measure.dispose();
      final value =
          Align(alignment: AlignmentDirectional.centerEnd, child: item.value);
      if (box.maxWidth < 270 || width > box.maxWidth * .38) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [label, const SizedBox(height: 4), value],
        );
      }
      return Row(children: [
        SizedBox(width: width + 10, child: label),
        Expanded(child: value),
      ]);
    });
  }

  @override
  Widget build(BuildContext context) => BeeSurface(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
          children: items
              .asMap()
              .entries
              .map((e) => Column(children: [
                    InkWell(
                        onTap: e.value.onTap,
                        child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                child: Row(children: [
                                  if (e.value.icon != null) ...[
                                    e.value.icon!,
                                    const SizedBox(width: 8)
                                  ],
                                  Expanded(child: _content(context, e.value)),
                                  if (e.value.onTap != null) ...[
                                    const SizedBox(width: 6),
                                    const BeeLineIcon('ChevronRight', size: 14)
                                  ]
                                ])))),
                    if (e.key < items.length - 1)
                      Divider(
                          height: 1,
                          color: Theme.of(context).dividerColor,
                          thickness: .6),
                  ]))
              .toList()));
}
