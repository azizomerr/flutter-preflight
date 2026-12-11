import 'package:flutter_preflight/flutter_preflight.dart';
import 'package:test/test.dart';

import '../fixtures/test_project_builder.dart';

const String _validManifest = '''
{
  "name": "Sample App",
  "short_name": "Sample",
  "description": "Tracks pet vaccinations.",
  "icons": [
    {"src": "icons/Icon-192.png", "sizes": "192x192", "type": "image/png"},
    {"src": "icons/Icon-512.png", "sizes": "512x512", "type": "image/png"}
  ]
}
''';

void main() {
  group('web-pwa-manifest', () {
    late TestProjectBuilder builder;

    const runner = PreflightRunner(
      rules: <PreflightRule>[WebPwaManifestRule()],
    );

    setUp(() {
      builder = TestProjectBuilder()..seedValidFlutterApp();
    });

    tearDown(() {
      builder.dispose();
    });

    void writeManifest(String json) => builder.writeFile(
          'web/manifest.json',
          json,
        );

    void writeIcon(String path) => builder.writeBytes('web/$path', 1);

    List<String> titlesOf(PreflightReport report) =>
        report.findings.map((f) => f.title).toList();

    test('does nothing when the project has no web directory', () {
      final report = runner.run(builder.path);

      expect(report.findings, isEmpty);
    });

    test('passes for a valid manifest with existing icons', () {
      writeManifest(_validManifest);
      writeIcon('icons/Icon-192.png');
      writeIcon('icons/Icon-512.png');

      final report = runner.run(builder.path);

      expect(report.findings, isEmpty);
    });

    test('flags a missing manifest when web/ exists', () {
      builder.writeFile('web/index.html', '<html></html>');

      final report = runner.run(builder.path);

      expect(titlesOf(report), <String>['Missing web/manifest.json']);
    });

    test('flags invalid JSON', () {
      writeManifest('{ "name": ');

      final report = runner.run(builder.path);

      expect(titlesOf(report), <String>['Invalid JSON in web/manifest.json']);
    });

    test('flags a manifest that is not a JSON object', () {
      writeManifest('[]');

      final report = runner.run(builder.path);

      expect(
        titlesOf(report),
        <String>['web/manifest.json is not a JSON object'],
      );
    });

    test('flags an empty name', () {
      writeManifest('''
{
  "name": "",
  "short_name": "Sample",
  "icons": [{"src": "icons/Icon-192.png"}]
}
''');
      writeIcon('icons/Icon-192.png');

      final report = runner.run(builder.path);

      expect(
        titlesOf(report),
        <String>['Missing or empty "name" in web/manifest.json'],
      );
    });

    test('flags a missing short_name', () {
      writeManifest('''
{
  "name": "Sample App",
  "icons": [{"src": "icons/Icon-192.png"}]
}
''');
      writeIcon('icons/Icon-192.png');

      final report = runner.run(builder.path);

      expect(
        titlesOf(report),
        <String>['Missing or empty "short_name" in web/manifest.json'],
      );
    });

    test('flags the default Flutter template description', () {
      writeManifest('''
{
  "name": "Sample App",
  "short_name": "Sample",
  "description": "A new Flutter project.",
  "icons": [{"src": "icons/Icon-192.png"}]
}
''');
      writeIcon('icons/Icon-192.png');

      final report = runner.run(builder.path);

      expect(
        titlesOf(report),
        <String>['Template placeholder description in web/manifest.json'],
      );
    });

    test('flags a manifest without icons', () {
      writeManifest('{"name": "Sample App", "short_name": "Sample"}');

      final report = runner.run(builder.path);

      expect(
        titlesOf(report),
        <String>['Missing or empty "icons" in web/manifest.json'],
      );
    });

    test('flags an empty icons list', () {
      writeManifest('''
{"name": "Sample App", "short_name": "Sample", "icons": []}
''');

      final report = runner.run(builder.path);

      expect(
        titlesOf(report),
        <String>['Missing or empty "icons" in web/manifest.json'],
      );
    });

    test('flags an icon file that does not exist', () {
      writeManifest(_validManifest);
      writeIcon('icons/Icon-192.png');

      final report = runner.run(builder.path);

      expect(titlesOf(report),
          <String>['Icon file not found: icons/Icon-512.png']);
      expect(report.findings.single.severity, Severity.warning);
    });

    test('flags an icon entry without src', () {
      writeManifest('''
{
  "name": "Sample App",
  "short_name": "Sample",
  "icons": [{"sizes": "192x192"}]
}
''');

      final report = runner.run(builder.path);

      expect(
        titlesOf(report),
        <String>['Icon entry without "src" in web/manifest.json'],
      );
    });

    test('accepts ./ and / prefixed paths and skips remote icons', () {
      writeManifest('''
{
  "name": "Sample App",
  "short_name": "Sample",
  "icons": [
    {"src": "./icons/a.png"},
    {"src": "/icons/b.png"},
    {"src": "https://example.com/c.png"}
  ]
}
''');
      writeIcon('icons/a.png');
      writeIcon('icons/b.png');

      final report = runner.run(builder.path);

      expect(report.findings, isEmpty);
    });
  });
}
