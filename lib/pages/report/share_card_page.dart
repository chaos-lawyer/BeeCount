import 'package:flutter/material.dart';
import '../shared/scaffold/widgets/page_scaffold.dart';
import 'share/bindings/share_card_controls.dart';

/// Optional standalone route; production share entry points remain dialogs.
class ShareCardPage extends StatelessWidget {
  const ShareCardPage(
      {super.key,
      this.year,
      this.ledgerId,
      this.type,
      this.customStart,
      this.customEnd});
  final int? year, ledgerId;
  final String? type;
  final DateTime? customStart, customEnd;
  @override
  Widget build(BuildContext context) => V4PageScaffold(
          body: SafeArea(
        child: ShareCardControls(
            year: year,
            ledgerId: ledgerId,
            type: type,
            customStart: customStart,
            customEnd: customEnd),
      ));
}
