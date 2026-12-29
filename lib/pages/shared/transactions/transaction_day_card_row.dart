import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';

/// Build a single day card from lazy list rows, even for very busy days.
class TransactionDayCardRow extends StatelessWidget {
  const TransactionDayCardRow({
    super.key,
    required this.child,
    required this.first,
    required this.last,
    this.separated = false,
  });

  final Widget child;
  final bool first, last, separated;

  @override
  Widget build(BuildContext context) {
    const corner = Radius.circular(16);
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
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 0, 12, last && !first ? 5 : 0),
            child: child,
          ),
        ),
      ),
    );
  }
}
