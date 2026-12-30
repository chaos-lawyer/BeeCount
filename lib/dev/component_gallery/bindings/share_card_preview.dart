import 'package:flutter/material.dart';
import '../../../pages/main/analytics/bindings/analytics_data.dart';
import '../../../pages/report/share/bindings/share_card_controls.dart';

/// Production custom range data and original artwork, with native exports disabled.
class ShareCardPreview extends StatelessWidget {
  const ShareCardPreview({super.key});
  @override
  Widget build(BuildContext context) {
    final range = defaultCustomRange();
    return SizedBox(
        height: 680,
        child: ShareCardControls(
          type: 'custom',
          customStart: range.start,
          customEnd: range.end,
          previewOnly: true,
        ));
  }
}
