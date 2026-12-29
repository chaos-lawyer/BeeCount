import 'package:flutter/material.dart';
import 'package:beecount_ui/beecount_ui.dart';
import '../../transactions/transaction_presentation.dart';

class BeeTagLibraryItem {
  const BeeTagLibraryItem({required this.tag, required this.count});
  final BeeTagData tag;
  final String count;
}

/// Controlled library grid. The host supplies live counts, navigation and writes.
class BeeTagLibrary extends StatelessWidget {
  const BeeTagLibrary(
      {super.key,
      required this.items,
      required this.deleteLabel,
      required this.onOpen,
      required this.onDelete,
      this.controller,
      this.footer,
      this.enabled = true});
  final List<BeeTagLibraryItem> items;
  final String deleteLabel;
  final ValueChanged<String> onOpen, onDelete;
  final ScrollController? controller;
  final Widget? footer;
  final bool enabled;
  @override
  Widget build(BuildContext context) {
    final line = MediaQuery.textScalerOf(context).scale(14) / 14;
    return CustomScrollView(controller: controller, slivers: [
      SliverPadding(
          padding: const EdgeInsets.fromLTRB(17, 4, 17, 12),
          sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 240,
                  mainAxisExtent: 78 + 42 * line,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12),
              delegate: SliverChildBuilderDelegate((context, index) {
                final item = items[index];
                final tagColor = item.tag.color;
                return BeeSurface(
                    padding: EdgeInsets.zero,
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(children: [
                          // 柔和标签色渐变氛围
                          Positioned.fill(
                              child: IgnorePointer(
                                  child: DecoratedBox(
                                      decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: [
                                                tagColor.withValues(alpha: .10),
                                                tagColor.withValues(alpha: .02),
                                                Colors.transparent,
                                              ]))))),
                          // 右下角极淡大号 # 水印，消除中间空洞感
                          Positioned(
                              right: -4,
                              bottom: -14,
                              child: IgnorePointer(
                                  child: ExcludeSemantics(
                                      child: Text('#',
                                          style: TextStyle(
                                              fontSize: 66,
                                              fontWeight: FontWeight.w900,
                                              height: 1,
                                              color: tagColor.withValues(
                                                  alpha: .07)))))),
                          InkWell(
                              borderRadius: BorderRadius.circular(22),
                              onTap:
                                  enabled ? () => onOpen(item.tag.id) : null,
                              child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(12, 12, 6, 6),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                            child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                              Container(
                                                  width: 28,
                                                  height: 28,
                                                  decoration: BoxDecoration(
                                                      color: tagColor,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              9),
                                                      boxShadow: [
                                                        BoxShadow(
                                                            color: tagColor
                                                                .withValues(
                                                                    alpha: .24),
                                                            blurRadius: 6,
                                                            offset:
                                                                const Offset(
                                                                    0, 2))
                                                      ]),
                                                  alignment: Alignment.center,
                                                  child: const Text('#',
                                                      style: TextStyle(
                                                          fontSize: 15,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color:
                                                              Colors.white))),
                                              const SizedBox(width: 9),
                                              Expanded(
                                                  child: Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                              top: 3),
                                                      child: Text(
                                                          item.tag.label,
                                                          maxLines: 2,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: const TextStyle(
                                                              fontSize: 14,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600))))
                                            ])),
                                        Row(children: [
                                          Expanded(
                                              child: Align(
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 8,
                                                          vertical: 3),
                                                      decoration: BoxDecoration(
                                                          color: BeeCardTheme
                                                                  .of(context)
                                                              .soft,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                                      999)),
                                                      child: Text(item.count,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                              fontSize: 11,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                              color: Theme.of(
                                                                      context)
                                                                  .hintColor))))),
                                          BeeIconButton(
                                              label:
                                                  '$deleteLabel ${item.tag.label}',
                                              icon: const BeeLineIcon('Trash2',
                                                  size: 17),
                                              onPressed: enabled
                                                  ? () => onDelete(item.tag.id)
                                                  : null)
                                        ])
                                      ])))
                        ])));
              }, childCount: items.length))),
      if (footer != null)
        SliverPadding(
            padding: const EdgeInsets.fromLTRB(17, 0, 17, 24),
            sliver: SliverToBoxAdapter(child: footer)),
    ]);
  }
}
