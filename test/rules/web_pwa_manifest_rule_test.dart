import 'dart:io';

import 'package:flutter_preflight/flutter_preflight.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('web_pwa_manifest_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  ProjectContext makeContext() => ProjectContext(root: tempDir);

  test('returns no findings when web/ directory does not exist', () {
    const rule = WebPwaManifestRule();
    expect(rule.run(makeContext()), isEmpty);
  });

  test('warns when web/manifest.json is missing', () {
    Directory('${tempDir.path}/web').createSync();
    const rule = WebPwaManifestRule();
    final findings = rule.run(makeContext());
    expect(findings, hasLength(1));
    expect(findings.first.ruleId, 'web-pwa-manifest');
    expect(findings.first.severity, Severity.warning);
  });

  test('errors on malformed web/manifest.json', () {
    Directory('${tempDir.path}/web').createSync();
    File('${tempDir.path}/web/manifest.json').writeAsStringSync('{invalid json');
    const rule = WebPwaManifestRule();
    final findings = rule.run(makeContext());
    expect(findings, hasLength(1));
    expect(findings.first.severity, Severity.error);
  });

  test('flags placeholder name, missing icons, and missing icon files', () {
    Directory('${tempDir.path}/web/icons').createSync(recursive: true);
    File('${tempDir.path}/web/manifest.json').writeAsStringSync('''
{
  "name": "A new Flutter project.",
  "short_name": "flutter_app",
  "icons": [
    { "src": "icons/Icon-192.png", "sizes": "192x192", "type": "image/png" }
  ]
}
''');
    const rule = WebPwaManifestRule();
    final findings = rule.run(makeContext());
    expect(findings.length, 3);
  });

  test('passes when manifest and referenced icon files are valid', () {
    Directory('${tempDir.path}/web/icons').createSync(recursive: true);
    File('${tempDir.path}/web/icons/Icon-192.png').writeAsBytesSync(<int>[1, 2, 3]);
    File('${tempDir.path}/web/manifest.json').writeAsStringSync('''
{
  "name": "PageClock",
  "short_name": "PageClock",
  "icons": [
    { "src": "icons/Icon-192.png", "sizes": "192x192", "type": "image/png" }
  ]
}
''');
    const rule = WebPwaManifestRule();
    expect(rule.run(makeContext()), isEmpty);
  });
}
