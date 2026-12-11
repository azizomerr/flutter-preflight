import 'dart:io';

import 'package:xml/xml.dart';

import '../core/finding.dart';
import '../core/preflight_rule.dart';
import '../core/project_context.dart';
import '../core/severity.dart';

/// Verifies Android manifest and Gradle settings before Google Play release.
class AndroidReleaseChecksRule extends PreflightRule {
  /// Creates an [AndroidReleaseChecksRule].
  const AndroidReleaseChecksRule();

  static final RegExp _exampleAppId = RegExp(
    r'''applicationId\s*(?:=)?\s*["'](com\.example\.[^"']+)["']''',
  );
  static final RegExp _minSdkNumeric = RegExp(
    r'minSdk(?:Version)?\s*(?:=)?\s*(\d+)',
  );

  @override
  String get id => 'android-release-checks';

  @override
  String get name => 'Android Release Configuration';

  @override
  String get description =>
      'Checks AndroidManifest.xml and Gradle build configuration for debuggable '
      'flags, cleartext traffic, placeholder applicationId, and minSdk.';

  @override
  String get category => 'android';

  @override
  Severity get defaultSeverity => Severity.error;

  @override
  List<Finding> run(ProjectContext context) {
    final androidDir = context.directory('android');
    if (!androidDir.existsSync()) {
      return const <Finding>[];
    }

    final findings = <Finding>[];
    _checkManifest(context, findings);
    _checkGradle(context, findings);
    return findings;
  }

  void _checkManifest(ProjectContext context, List<Finding> findings) {
    const manifestRel = 'android/app/src/main/AndroidManifest.xml';
    final manifestFile = context.file(manifestRel);
    if (!manifestFile.existsSync()) {
      return;
    }

    final content = manifestFile.readAsStringSync();
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(content);
    } on XmlException catch (e) {
      findings.add(
        Finding(
          ruleId: id,
          severity: Severity.error,
          title: 'Malformed AndroidManifest.xml',
          message: 'Failed to parse $manifestRel: ${e.message}',
          file: manifestRel,
        ),
      );
      return;
    }

    for (final appElement in doc.findAllElements('application')) {
      final debuggable = appElement.getAttribute('android:debuggable');
      if (debuggable?.toLowerCase() == 'true') {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.error,
            title: 'android:debuggable="true" in main manifest',
            message:
                'AndroidManifest.xml sets android:debuggable="true". Google Play '
                'rejects release bundles built with debuggable enabled.',
            file: manifestRel,
            line: ProjectContext.findLine(content, 'android:debuggable'),
            hint:
                'Remove android:debuggable="true" from main AndroidManifest.xml.',
          ),
        );
      }

      final cleartext = appElement.getAttribute('android:usesCleartextTraffic');
      if (cleartext?.toLowerCase() == 'true') {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.warning,
            title: 'Cleartext HTTP traffic enabled on Android',
            message:
                'AndroidManifest.xml sets android:usesCleartextTraffic="true", '
                'allowing unencrypted HTTP network requests in release builds.',
            file: manifestRel,
            line: ProjectContext.findLine(
              content,
              'android:usesCleartextTraffic',
            ),
            hint:
                'Use HTTPS or restrict cleartext traffic to debug manifests / '
                'specific domains via network_security_config.xml.',
          ),
        );
      }
    }
  }

  void _checkGradle(ProjectContext context, List<Finding> findings) {
    const candidates = <String>[
      'android/app/build.gradle.kts',
      'android/app/build.gradle',
    ];

    File? gradleFile;
    String? gradleRel;
    for (final rel in candidates) {
      final f = context.file(rel);
      if (f.existsSync()) {
        gradleFile = f;
        gradleRel = rel;
        break;
      }
    }

    if (gradleFile == null || gradleRel == null) {
      return;
    }

    final content = gradleFile.readAsStringSync();
    final appIdMatch = _exampleAppId.firstMatch(content);
    if (appIdMatch != null) {
      findings.add(
        Finding(
          ruleId: id,
          severity: Severity.error,
          title: 'Placeholder com.example applicationId',
          message:
              'Gradle applicationId is still "${appIdMatch.group(1)}". Google '
              'Play rejects apps using the com.example namespace.',
          file: gradleRel,
          line: ProjectContext.findLine(content, _exampleAppId),
          hint: 'Change applicationId to your own reverse-domain identifier.',
        ),
      );
    }

    final sdkMatch = _minSdkNumeric.firstMatch(content);
    if (sdkMatch != null) {
      final sdk = int.tryParse(sdkMatch.group(1)!);
      if (sdk != null && sdk < context.config.minAndroidSdk) {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.warning,
            title: 'Android minSdk below configured threshold',
            message:
                'minSdk is set to $sdk in $gradleRel, below the configured '
                'minimum of ${context.config.minAndroidSdk}.',
            file: gradleRel,
            line: ProjectContext.findLine(content, _minSdkNumeric),
            hint: 'Raise minSdk to at least ${context.config.minAndroidSdk} or '
                'keep flutter.minSdkVersion.',
          ),
        );
      }
    }
  }
}
