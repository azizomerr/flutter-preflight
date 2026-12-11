import 'package:flutter_preflight/flutter_preflight.dart';
import 'package:test/test.dart';

void main() {
  group('PlistParser', () {
    test('parses nested dicts, arrays, booleans, numbers, and strings', () {
      const xml = '''
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>MyApp</string>
  <key>NSPrivacyTracking</key>
  <false/>
  <key>BuildNumber</key>
  <integer>42</integer>
  <key>Items</key>
  <array>
    <dict>
      <key>Code</key>
      <string>CA92.1</string>
    </dict>
  </array>
</dict>
</plist>
''';

      final parsed = PlistParser.parseDict(xml);
      expect(parsed['CFBundleName'], equals('MyApp'));
      expect(parsed['NSPrivacyTracking'], isFalse);
      expect(parsed['BuildNumber'], equals(42));

      final items = parsed['Items'] as List<Object?>;
      expect(items, hasLength(1));
      final first = items.first as Map<String, Object?>;
      expect(first['Code'], equals('CA92.1'));
    });

    test('finds 1-based line number of key', () {
      const xml =
          '<plist>\n<dict>\n  <key>NSCameraUsageDescription</key>\n  <string>Camera</string>\n</dict>\n</plist>';
      expect(PlistParser.lineOfKey(xml, 'NSCameraUsageDescription'), equals(3));
      expect(PlistParser.lineOfKey(xml, 'MissingKey'), isNull);
    });

    test('throws FormatException on malformed XML', () {
      expect(
        () => PlistParser.parseDict('<plist><dict><key>Broken</plist>'),
        throwsFormatException,
      );
    });
  });
}
