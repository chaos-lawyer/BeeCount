import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';

/// Build a single day card from lazy list rows, even for very busy days.
class TransactionDayCardRow extends StatelessWidget {
  const TransactionDayCardRow({
    super.key,
    this.header,
    this.child,
    required this.first,
    required this.last,
    this.separated = false,
  })  : assert(header != null || child != null),
        assert(header == null || first);

  static const horizontalInset = 12.0;

  /// A day can have a separate virtual header row, or a header above its
  /// first transaction. Keep the header outside the transaction padding so
  /// the card itself clips its press feedback to the two top corners.
  final Widget? header;
  final Widget? child;
  final bool first, last, separated;

  @override
  Widget build(BuildContext context) {
    const corner = Radius.circular(16);
    final body = Padding(
      padding: EdgeInsets.fromLTRB(
          horizontalInset, 0, horizontalInset, last && !first ? 5 : 0),
      child: child,
    );
    return Padding(
      padding: EdgeInsets.only(top: separated ? 12 : 0),
      child: Material(
        color: BeeCardTheme.of(context).surface,
        borderRadius: BorderRadius.vertical(
          top: first ? corner : Radius.zero,
          bottom: last ? corner : Radius.zero,
        ),
        clipBehavior: first || last ? Clip.antiAlias : Clip.none,
        child: SizedBox(
          width: double.infinity,
          child: header == null
              ? body
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  header!,
                  const Divider(
                    height: 1,
                    thickness: .6,
                    indent: horizontalInset,
                    endIndent: horizontalInset,
                  ),
                  if (child != null) body,
                ]),
        ),
      ),
    );
  }
}
