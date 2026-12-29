import 'package:flutter/material.dart';
import 'package:beecount_ui/beecount_ui.dart' show BeeMotion;
import 'detail/bindings/transaction_detail_controls.dart';

/// Reopening resolves the latest local record from stable transaction/ledger IDs.
class TransactionDetailPage extends StatelessWidget {
  const TransactionDetailPage(
      {super.key,
      required this.transactionId,
      this.ledgerId,
      this.allLedgers = false});
  final int transactionId;
  final int? ledgerId;
  final bool allLedgers;
  @override
  Widget build(BuildContext context) => TransactionDetailControls(
      transactionId: transactionId, ledgerId: ledgerId, allLedgers: allLedgers);
}

/// Identifies a journal with a summary beside it. Keep the feed mounted when
/// resizing, and use the summary's space to inspect a transaction on a tablet.
class JournalDetailRegion extends InheritedWidget {
  const JournalDetailRegion(
      {super.key,
      required this.leadingInset,
      required this.split,
      required super.child});
  final double leadingInset;
  final bool split;

  static const minimumWidth = 740.0;
  static double summaryWidth(double width) => (width * .42).clamp(344, 460);

  static JournalDetailRegion? of(BuildContext context) {
    final region =
        context.dependOnInheritedWidgetOfExactType<JournalDetailRegion>();
    return region?.split == true ? region : null;
  }

  @override
  bool updateShouldNotify(JournalDetailRegion oldWidget) =>
      split != oldWidget.split || leadingInset != oldWidget.leadingInset;

  Future<void> open(BuildContext context, TransactionDetailPage page) async {
    final inset = leadingInset;
    await showGeneralDialog<void>(
        context: context,
        barrierLabel:
            MaterialLocalizations.of(context).modalBarrierDismissLabel,
        barrierDismissible: true,
        barrierColor: Colors.black12,
        transitionDuration:
            BeeMotion.duration(context, const Duration(milliseconds: 180)),
        pageBuilder: (context, _, __) => LayoutBuilder(builder: (context, box) {
              final available = box.maxWidth - inset;
              final width = available >= minimumWidth
                  ? summaryWidth(available) + inset
                  : box.maxWidth;
              final media = MediaQuery.of(context);
              return Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SizedBox(
                      width: width,
                      height: box.maxHeight,
                      child: MediaQuery(
                          data:
                              media.copyWith(size: Size(width, box.maxHeight)),
                          child: page)));
            }));
  }
}
