import 'dart:convert';

import '../core/finding.dart';
import '../core/preflight_rule.dart';
import '../core/project_context.dart';
import '../core/severity.dart';

/// Validates `web/manifest.json` and referenced icon assets for Flutter Web PWAs.
class WebPwaManifestRule extends PreflightRule {
  /// Creates a [WebPwaManifestRule].
  const WebPwaManifestRule();

  static const Set<String> _placeholderValues = <String>{
    'a new flutter project.',
    'flutter_app',
  };

  @override
  String get id => 'web-pwa-manifest';

  @override
  String get name => 'Web PWA Manifest';

  @override
  String get description =>
      'Verifies that web/manifest.json exists, is valid JSON, defines '
      'non-empty name/short_name/icons, and references existing icon files.';

  @override
  String get category => 'web';

  @override
  Severity get defaultSeverity => Severity.warning;

  @override
  List<Finding> run(ProjectContext context) {
    final webDir = context.directory('web');
    if (!webDir.existsSync()) {
      return const <Finding>[];
    }

    const manifestPath = 'web/manifest.json';
    final manifestFile = context.file(manifestPath);
    if (!manifestFile.existsSync()) {
      return const <Finding>[
        Finding(
          ruleId: 'web-pwa-manifest',
          severity: Severity.warning,
          title: 'Missing web/manifest.json',
          message:
              'web/manifest.json was not found. A valid web app manifest is '
              'required for installable Flutter Web PWAs.',
          file: manifestPath,
          hint: 'Add web/manifest.json with name, short_name, and icons.',
        ),
      ];
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(manifestFile.readAsStringSync());
    } on FormatException catch (e) {
      return <Finding>[
        Finding(
          ruleId: id,
          severity: Severity.error,
          title: 'Malformed web/manifest.json',
          message: 'Failed to parse $manifestPath: ${e.message}',
          file: manifestPath,
          hint: 'Ensure web/manifest.json contains valid JSON.',
        ),
      ];
    }

    if (decoded is! Map<String, Object?>) {
      return <Finding>[
        Finding(
          ruleId: id,
          severity: Severity.error,
          title: 'Invalid web/manifest.json root',
          message: '$manifestPath must contain a JSON object at the root.',
          file: manifestPath,
          hint: 'Replace the root value with a JSON object.',
        ),
      ];
    }

    final findings = <Finding>[];

    for (final field in const <String>['name', 'short_name']) {
      final value = decoded[field];
      if (value is! String || value.trim().isEmpty) {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.warning,
            title: 'Missing or empty "$field" in web/manifest.json',
            message: '$manifestPath should define a non-empty "$field".',
            file: manifestPath,
            hint: 'Set "$field" to your application name.',
          ),
        );
      } else if (_placeholderValues.contains(value.trim().toLowerCase())) {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.warning,
            title: 'Default placeholder "$field" in web/manifest.json',
            message:
                '$manifestPath still uses the default Flutter placeholder '
                'value "$value" for "$field".',
            file: manifestPath,
            hint: 'Replace "$value" with your actual application name.',
          ),
        );
      }
    }

    final icons = decoded['icons'];
    if (icons is! List || icons.isEmpty) {
      findings.add(
        Finding(
          ruleId: id,
          severity: Severity.warning,
          title: 'Missing or empty "icons" in web/manifest.json',
          message: '$manifestPath should declare at least one PWA icon entry.',
          file: manifestPath,
          hint: 'Add icon entries under "icons" pointing to files in web/.',
        ),
      );
      return findings;
    }

    for (final entry in icons) {
      if (entry is! Map<String, Object?>) continue;
      final src = entry['src'];
      if (src is! String || src.trim().isEmpty) continue;
      final normalized = src.trim().startsWith('/')
          ? src.trim().substring(1)
          : src.trim();
      final iconPath = 'web/$normalized';
      if (!context.file(iconPath).existsSync()) {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.warning,
            title: 'Missing PWA icon file: $iconPath',
            message:
                '$manifestPath references "$src", but $iconPath does not exist.',
            file: manifestPath,
            hint: 'Add the missing icon file at $iconPath or update "src".',
          ),
        );
      }
    }

    return findings;
  }
}
