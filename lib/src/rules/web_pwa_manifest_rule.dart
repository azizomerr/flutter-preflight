import 'dart:convert';

import '../core/finding.dart';
import '../core/preflight_rule.dart';
import '../core/project_context.dart';
import '../core/severity.dart';

/// Validates the Flutter web PWA manifest at `web/manifest.json`.
class WebPwaManifestRule extends PreflightRule {
  /// Creates a [WebPwaManifestRule].
  const WebPwaManifestRule();

  static const String _manifestPath = 'web/manifest.json';

  @override
  String get id => 'web-pwa-manifest';

  @override
  String get name => 'Web PWA Manifest';

  @override
  String get description =>
      'Checks that web/manifest.json is valid JSON, has non-empty name, '
      'short_name and icons, and that every referenced icon file exists.';

  @override
  String get category => 'web';

  @override
  Severity get defaultSeverity => Severity.warning;

  @override
  List<Finding> run(ProjectContext context) {
    if (!context.directory('web').existsSync()) {
      return const <Finding>[];
    }

    final manifestFile = context.file(_manifestPath);
    if (!manifestFile.existsSync()) {
      return <Finding>[
        Finding(
          ruleId: id,
          severity: defaultSeverity,
          title: 'Missing web/manifest.json',
          message: 'The web/ directory exists but web/manifest.json was not '
              'found, so the app cannot be installed as a PWA.',
          file: _manifestPath,
          hint: 'Add web/manifest.json (flutter create --platforms=web . '
              'generates one).',
        ),
      ];
    }

    Object? decoded;
    try {
      decoded = jsonDecode(manifestFile.readAsStringSync());
    } on FormatException catch (e) {
      return <Finding>[
        Finding(
          ruleId: id,
          severity: defaultSeverity,
          title: 'Invalid JSON in web/manifest.json',
          message: 'web/manifest.json could not be parsed: ${e.message}',
          file: _manifestPath,
          hint: 'Fix the JSON syntax, such as trailing commas or missing '
              'quotes.',
        ),
      ];
    }

    if (decoded is! Map<String, dynamic>) {
      return <Finding>[
        Finding(
          ruleId: id,
          severity: defaultSeverity,
          title: 'web/manifest.json is not a JSON object',
          message: 'The manifest must be a JSON object with fields such as '
              'name, short_name and icons.',
          file: _manifestPath,
          hint: 'Wrap the manifest fields in a single { ... } object.',
        ),
      ];
    }

    // The name, short_name and icons checks are added in the next step.
    return const <Finding>[];
  }
}
