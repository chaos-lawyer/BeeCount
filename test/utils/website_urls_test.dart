import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:beecount/utils/website_urls.dart';

void main() {
  for (final (locale, prefix) in [
    (const Locale('zh'), ''),
    (const Locale('zh', 'TW'), ''),
    (const Locale('en'), '/en'),
    (null, ''),
  ]) {
    test('Help and privacy retain the selected language for $locale', () {
      final base = 'https://count.beejz.com$prefix';
      expect(WebsiteUrls.docs(locale), '$base/docs/intro');
      expect(WebsiteUrls.docsEmbed(locale, dark: false, primaryHex: 'ffcc00'),
          '$base/docs/intro?embed=1&theme=light&primary=ffcc00');
      expect(WebsiteUrls.privacy(locale, dark: true, primaryHex: '123456'),
          '$base/privacy?embed=1&theme=dark&primary=123456');
    });
  }
}
