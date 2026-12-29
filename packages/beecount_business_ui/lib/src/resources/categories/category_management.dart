import 'package:flutter/material.dart';
import 'package:beecount_ui/beecount_ui.dart';

/// The host resolves category names, images, counts and mutations.
class BeeManagedCategory {
  const BeeManagedCategory(
      {required this.id,
      required this.name,
      required this.icon,
      required this.detail,
      this.children = const [],
      this.isDefault = false});
  final String id, name, detail;
  final Widget icon;
  final List<BeeManagedCategory> children;
  final bool isDefault;
}

class BeeCategoryManagementList extends StatefulWidget {
  const BeeCategoryManagementList(
      {super.key,
      required this.items,
      required this.onEdit,
      required this.onManageChildren,
      required this.onReorder,
      required this.manageLabel,
      required this.reorderLabel,
      this.empty,
      this.footer});
  final List<BeeManagedCategory> items;
  final ValueChanged<String> onEdit, onManageChildren;
  final ReorderCallback onReorder;
  final String manageLabel, reorderLabel;
  final Widget? empty, footer;
  @override
  State<BeeCategoryManagementList> createState() =>
      _BeeCategoryManagementListState();
}

class _BeeCategoryManagementListState extends State<BeeCategoryManagementList> {
  final _expanded = <String>{};
  bool _reordering = false;
  Widget _chip(BuildContext context, String label, Widget icon,
          VoidCallback onTap) =>
      Semantics(
          button: true,
          label: label,
          onTap: onTap,
          child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: onTap,
              child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 44),
                  child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: ExcludeSemantics(
                          child: Material(
                              color: BeeCardTheme.of(context).soft,
                              borderRadius: BorderRadius.circular(11),
                              child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 9),
                                  child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                            width: 15, height: 15, child: icon),
                                        const SizedBox(width: 6),
                                        Flexible(
                                            child: Text(label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    fontSize: 12)))
                                      ]))))))));

  @override
  Widget build(BuildContext context) => ReorderableListView.builder(
      padding: EdgeInsets.fromLTRB(
          17, 8, 17, 24 + MediaQuery.paddingOf(context).bottom),
      buildDefaultDragHandles: false,
      itemCount: widget.items.length,
      onReorderStart: (_) => setState(() => _reordering = true),
      onReorderEnd: (_) => setState(() => _reordering = false),
      onReorder: widget.onReorder,
      header: widget.items.isEmpty ? widget.empty : null,
      footer: widget.footer,
      itemBuilder: (context, index) {
        final item = widget.items[index];
        final expanded =
            item.children.isNotEmpty && _expanded.contains(item.id);
        final duration = BeeMotion.duration(context, BeeMotion.expand);
        final color = Theme.of(context).colorScheme.onSurface;
        return TickerMode(
            key: ValueKey(item.id),
            enabled: !_reordering,
            child: BeeSurface(
                borderRadius: BorderRadius.vertical(
                    top: index == 0 ? const Radius.circular(22) : Radius.zero,
                    bottom: index == widget.items.length - 1
                        ? const Radius.circular(22)
                        : Radius.zero),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(alpha: .09),
                                borderRadius: BorderRadius.circular(12)),
                            child: Center(child: item.icon))),
                    const SizedBox(width: 10),
                    Expanded(
                        child: InkWell(
                            onTap: item.children.isEmpty
                                ? () => widget.onEdit(item.id)
                                : _reordering
                                    ? null
                                    : () => setState(() => expanded
                                        ? _expanded.remove(item.id)
                                        : _expanded.add(item.id)),
                            child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        Flexible(
                                            child: Text(item.name,
                                                style: TextStyle(
                                                    fontSize: 14,
                                                    color: color))),
                                        if (item.children.isNotEmpty) ...[
                                          const SizedBox(width: 6),
                                          AnimatedRotation(
                                              turns: expanded ? .5 : 0,
                                              duration: duration,
                                              curve: BeeMotion.curve,
                                              child: const BeeLineIcon(
                                                  'ChevronDown',
                                                  size: 14))
                                        ]
                                      ]),
                                      const SizedBox(height: 3),
                                      Text(item.detail,
                                          style: TextStyle(
                                              fontSize: 11,
                                              color:
                                                  Theme.of(context).hintColor)),
                                    ])))),
                    if (item.isDefault) const BeeLineIcon('Check', size: 15),
                    IconButton(
                        onPressed: () => widget.onEdit(item.id),
                        icon: const BeeLineIcon('ChevronRight', size: 17)),
                    Semantics(
                        label: '${widget.reorderLabel} ${item.name}',
                        child: MouseRegion(
                            cursor: SystemMouseCursors.grab,
                            child: ReorderableDragStartListener(
                                key: ValueKey('category-reorder-${item.id}'),
                                index: index,
                                // The complete trailing area accepts a drag.
                                // Do not add a long-press Tooltip here: it
                                // competes with holding and moving the handle.
                                child: SizedBox(
                                    width: 48,
                                    height: 60,
                                    child: ColoredBox(
                                        color: Colors.transparent,
                                        child: Center(
                                            child: Container(
                                                width: 32,
                                                height: 38,
                                                decoration: BoxDecoration(
                                                    color:
                                                        BeeCardTheme.of(context)
                                                            .soft,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10)),
                                                child: Center(
                                                    child: BeeLineIcon(
                                                        'GripVertical',
                                                        size: 20,
                                                        color: Theme.of(context)
                                                            .hintColor))))))))),
                  ]),
                  if (item.children.isNotEmpty)
                    TweenAnimationBuilder<double>(
                        tween: Tween(end: expanded ? 1 : 0),
                        duration: duration,
                        curve: BeeMotion.curve,
                        builder: (context, height, child) => height == 0
                            ? const SizedBox.shrink()
                            : IgnorePointer(
                                ignoring: !expanded,
                                child: ClipRect(
                                    child: Align(
                                        alignment: Alignment.topCenter,
                                        heightFactor: height,
                                        child: child))),
                        child: Padding(
                            padding: const EdgeInsets.fromLTRB(44, 0, 4, 10),
                            child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                    color: BeeCardTheme.of(context)
                                        .soft
                                        .withValues(alpha: .55),
                                    borderRadius: BorderRadius.circular(14)),
                                child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                      ...item.children.map((child) => _chip(
                                          context,
                                          child.name,
                                          child.icon,
                                      () => widget.onEdit(child.id))),
                                  _chip(
                                      context,
                                      widget.manageLabel,
                                      const BeeLineIcon('Settings2', size: 15),
                                      () => widget.onManageChildren(item.id)),
                                ]))))),
                  if (index < widget.items.length - 1)
                    Padding(
                        padding: const EdgeInsets.only(left: 46),
                        child: Divider(
                            height: 1,
                            thickness: .6,
                            color: Theme.of(context).dividerColor)),
                ])));
      });
}

/// The host owns parent actions and the dialog scroll boundary.
/// All child names, original/custom icons, counts and edit callbacks are supplied.
class BeeCategoryChildrenGrid extends StatelessWidget {
  const BeeCategoryChildrenGrid({
    super.key,
    required this.items,
    required this.emptyLabel,
    required this.onEdit,
    this.onReorder,
    this.reorderLabel,
  });
  final List<BeeManagedCategory> items;
  final String emptyLabel;
  final ValueChanged<String> onEdit;
  final ReorderCallback? onReorder;
  final String? reorderLabel;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(emptyLabel,
              style:
                  TextStyle(fontSize: 13, color: Theme.of(context).hintColor)));
    }
    if (onReorder != null && items.length > 1) {
      return ReorderableListView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: items.length,
        onReorder: onReorder!,
        itemBuilder: (context, index) {
          final item = items[index];
          return Column(
            key: ValueKey('subcategory-row-${item.id}'),
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => onEdit(item.id),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: BeeCardTheme.of(context).soft,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              padding: const EdgeInsets.all(7),
                              child: item.icon,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    item.detail,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Theme.of(context).hintColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    label: '${reorderLabel ?? ''} ${item.name}'.trim(),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: ReorderableDragStartListener(
                        key: ValueKey('subcategory-reorder-${item.id}'),
                        index: index,
                        child: SizedBox(
                          width: 44,
                          height: 48,
                          child: ColoredBox(
                            color: Colors.transparent,
                            child: Center(
                              child: Container(
                                width: 30,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: BeeCardTheme.of(context).soft,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Center(
                                  child: BeeLineIcon(
                                    'GripVertical',
                                    size: 18,
                                    color: Theme.of(context).hintColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (index < items.length - 1)
                Divider(
                  height: 1,
                  thickness: .6,
                  color: Theme.of(context).dividerColor,
                ),
            ],
          );
        },
      );
    }
    return LayoutBuilder(builder: (context, bounds) {
      final scaler = MediaQuery.textScalerOf(context);
      final height = 51 + scaler.scale(12) * 2.8 + scaler.scale(10) * 1.4;
      return Column(mainAxisSize: MainAxisSize.min, children: [
        GridView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: bounds.maxWidth < 300 ? 3 : 4,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                mainAxisExtent: height),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Semantics(
                  button: true,
                  label: '${item.name}，${item.detail}',
                  child: InkWell(
                      onTap: () => onEdit(item.id),
                      borderRadius: BorderRadius.circular(13),
                      child: ExcludeSemantics(
                          child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Column(children: [
                                Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                        color: BeeCardTheme.of(context).soft,
                                        borderRadius:
                                            BorderRadius.circular(12)),
                                    padding: const EdgeInsets.all(8),
                                    child: item.icon),
                                const SizedBox(height: 5),
                                Text(item.name,
                                    maxLines: 2,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 12, height: 1.4)),
                                Text(item.detail,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 10,
                                        height: 1.4,
                                        color: Theme.of(context).hintColor))
                              ])))));
            }),
      ]);
    });
  }
}
