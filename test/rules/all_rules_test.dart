import 'package:flutter_preflight/flutter_preflight.dart';
import 'package:test/test.dart';

import '../fixtures/test_project_builder.dart';

void main() {
  group('Preflight rules', () {
    late TestProjectBuilder builder;

    setUp(() {
      builder = TestProjectBuilder();
    });

    tearDown(() {
      builder.dispose();
    });

    test('valid baseline Flutter app passes with zero findings', () {
      builder.seedValidFlutterApp();
      const runner = PreflightRunner(rules: RuleRegistry.allRules);
      final report = runner.run(builder.path);

      expect(report.findings, isEmpty);
      expect(report.executedRuleIds, hasLength(RuleRegistry.allRules.length));
    });

    test('pubspec-version flags missing build number and path dependency', () {
      builder.seedValidFlutterApp(
        version: '1.2.0',
        extraDeps: '  shared_core:\n    path: ../shared_core',
      );
      const runner = PreflightRunner(
        rules: <PreflightRule>[PubspecVersionRule()],
      );
      final report = runner.run(builder.path);

      expect(
        report.findings.map((f) => f.title),
        containsAll(<String>[
          'Missing build number in app version',
          'Local path dependency in runtime dependencies',
        ]),
      );
    });

    test('ios-plist-permissions catches missing key for camera package', () {
      builder.seedValidFlutterApp(extraDeps: '  camera: ^0.11.0');
      const runner = PreflightRunner(
        rules: <PreflightRule>[IosPlistPermissionsRule()],
      );
      final report = runner.run(builder.path);

      expect(report.errorCount, equals(1));
      expect(
          report.findings.single.title, contains('NSCameraUsageDescription'));
    });

    test('ios-plist-permissions passes when camera key is descriptive', () {
      builder.seedValidFlutterApp(
        extraDeps: '  camera: ^0.11.0',
        extraPlistKeys: '''
  <key>NSCameraUsageDescription</key>
  <string>Used to scan pet vaccination cards.</string>''',
      );
      const runner = PreflightRunner(
        rules: <PreflightRule>[IosPlistPermissionsRule()],
      );
      final report = runner.run(builder.path);

      expect(report.findings, isEmpty);
    });

    test('ios-plist-permissions flags placeholder usage description', () {
      builder.seedValidFlutterApp(
        extraPlistKeys: '''
  <key>NSCameraUsageDescription</key>
  <string>TODO</string>''',
      );
      const runner = PreflightRunner(
        rules: <PreflightRule>[IosPlistPermissionsRule()],
      );
      final report = runner.run(builder.path);

      expect(report.errorCount, equals(1));
      expect(report.findings.single.title, contains('Empty or placeholder'));
    });

    test('ios-privacy-manifest catches missing reason codes', () {
      builder.seedValidFlutterApp(
        privacyManifest: '''
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
  <key>NSPrivacyTracking</key>
  <false/>
  <key>NSPrivacyAccessedAPITypes</key>
  <array>
    <dict>
      <key>NSPrivacyAccessedAPIType</key>
      <string>NSPrivacyAccessedAPICategoryUserDefaults</string>
      <key>NSPrivacyAccessedAPITypeReasons</key>
      <array/>
    </dict>
  </array>
</dict>
</plist>
''',
      );
      const runner = PreflightRunner(
        rules: <PreflightRule>[IosPrivacyManifestRule()],
      );
      final report = runner.run(builder.path);

      expect(report.errorCount, equals(1));
      expect(report.findings.single.title, contains('Missing Required Reason'));
    });

    test('ios-deployment-target catches Podfile and Xcode mismatch', () {
      builder.seedValidFlutterApp(
        podfileTarget: "platform :ios, '14.0'",
        pbxprojTarget: 'IPHONEOS_DEPLOYMENT_TARGET = 12.0;',
      );
      const runner = PreflightRunner(
        rules: <PreflightRule>[IosDeploymentTargetRule()],
      );
      final report = runner.run(builder.path);

      expect(
        report.findings.map((f) => f.title),
        contains('Podfile and Xcode deployment target mismatch'),
      );
    });

    test('android-release-checks flags debuggable and com.example id', () {
      builder.seedValidFlutterApp(
        applicationId: 'com.example.demo',
        androidMinSdk: '19',
        manifestAttrs: 'android:debuggable="true"',
      );
      const runner = PreflightRunner(
        rules: <PreflightRule>[AndroidReleaseChecksRule()],
      );
      final report = runner.run(builder.path);

      expect(
        report.findings.map((f) => f.title),
        containsAll(<String>[
          'android:debuggable="true" in main manifest',
          'Placeholder com.example applicationId',
          'Android minSdk below configured threshold',
        ]),
      );
    });

    test('unused-large-assets detects oversized and unreferenced assets', () {
      builder.seedValidFlutterApp(
        assetsYaml: '''
flutter:
  assets:
    - assets/hero.png
''',
      );
      builder.writeBytes('assets/hero.png', 200 * 1024);

      const runner = PreflightRunner(
        rules: <PreflightRule>[UnusedLargeAssetsRule()],
      );
      final report = runner.run(
        builder.path,
        config: const PreflightConfig(maxAssetSizeKb: 100),
      );

      expect(
        report.findings.map((f) => f.title),
        containsAll(<String>[
          'Oversized asset (200 KiB)',
          'Potentially unused asset',
        ]),
      );
    });

    test('secret-leak detects hardcoded tokens and redacts output', () {
      builder.seedValidFlutterApp();
      const fakeStripePart1 = 'sk_live_';
      const fakeStripePart2 = '9876543210abcdef1234';
      builder.writeFile(
        'lib/secrets.dart',
        "const stripe = '$fakeStripePart1$fakeStripePart2';\n",
      );

      const runner = PreflightRunner(rules: <PreflightRule>[SecretLeakRule()]);
      final report = runner.run(builder.path);

      expect(report.errorCount, equals(1));
      expect(report.findings.single.message, isNot(contains(fakeStripePart2)));
      expect(report.findings.single.message, contains('...1234'));
    });

    test('preflight.yaml disables rules and overrides severities', () {
      builder.seedValidFlutterApp(extraDeps: '  camera: ^0.11.0');
      builder.writeFile('preflight.yaml', '''
ignore_rules:
  - ios-privacy-manifest
rules:
  ios-plist-permissions: warning
fail_on: error
''');

      const runner = PreflightRunner(rules: RuleRegistry.allRules);
      final report = runner.run(builder.path);

      expect(report.skippedRuleIds, contains('ios-privacy-manifest'));
      expect(report.errorCount, equals(0));
      expect(report.warningCount, equals(1));
      expect(report.hasFailuresAtOrAbove(Severity.error), isFalse);
    });
  });
}
