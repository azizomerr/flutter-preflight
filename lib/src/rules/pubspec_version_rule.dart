import '../core/finding.dart';
import '../core/preflight_rule.dart';
import '../core/project_context.dart';
import '../core/severity.dart';

/// Verifies `pubspec.yaml` presence, release versioning, and dependency hygiene.
class PubspecVersionRule extends PreflightRule {
  /// Creates a [PubspecVersionRule].
  const PubspecVersionRule();

  static final RegExp _semverWithOptionalBuild = RegExp(
    r'^(\d+)\.(\d+)\.(\d+)(?:-[0-9A-Za-z.-]+)?(?:\+(\d+))?$',
  );

  @override
  String get id => 'pubspec-version';

  @override
  String get name => 'Pubspec Version & Dependencies';

  @override
  String get description =>
      'Checks that pubspec.yaml exists, specifies a valid version with a '
      'build number for apps, and avoids local path dependencies.';

  @override
  String get category => 'pubspec';

  @override
  Severity get defaultSeverity => Severity.error;

  @override
  List<Finding> run(ProjectContext context) {
    if (context.pubspecError != null) {
      return <Finding>[
        Finding(
          ruleId: id,
          severity: Severity.error,
          title: 'Invalid pubspec.yaml',
          message: 'Failed to parse pubspec.yaml: ${context.pubspecError}',
          file: 'pubspec.yaml',
          hint: 'Fix the YAML syntax error in pubspec.yaml.',
        ),
      ];
    }

    final pubspec = context.pubspec;
    if (pubspec == null) {
      return <Finding>[
        Finding(
          ruleId: id,
          severity: Severity.error,
          title: 'Missing pubspec.yaml',
          message: 'No pubspec.yaml file found in the project root.',
          file: 'pubspec.yaml',
          hint:
              'Run flutter_preflight from the root of a Flutter or Dart project.',
        ),
      ];
    }

    final findings = <Finding>[];
    final version = pubspec.version?.trim();
    final hasMobileTargets = context.directory('ios').existsSync() ||
        context.directory('android').existsSync();

    if (version == null || version.isEmpty) {
      findings.add(
        Finding(
          ruleId: id,
          severity: hasMobileTargets ? Severity.error : Severity.warning,
          title: 'Missing package version',
          message: 'pubspec.yaml does not declare a "version" field.',
          file: 'pubspec.yaml',
          line: 1,
          hint: 'Add a semantic version such as "version: 1.0.0+1".',
        ),
      );
    } else {
      final match = _semverWithOptionalBuild.firstMatch(version);
      final line = ProjectContext.findLine(
        pubspec.rawContent,
        RegExp(r'^\s*version\s*:'),
      );
      if (match == null) {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.error,
            title: 'Invalid version format',
            message:
                'Version "$version" is not valid semantic versioning (expected X.Y.Z or X.Y.Z+build).',
            file: 'pubspec.yaml',
            line: line,
            hint: 'Use a valid version like "1.0.0+1".',
          ),
        );
      } else if (hasMobileTargets && match.group(4) == null) {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.warning,
            title: 'Missing build number in app version',
            message:
                'Version "$version" omits the "+build" number (e.g. "+1"). '
                'App Store Connect and Google Play require an incrementing build number.',
            file: 'pubspec.yaml',
            line: line,
            hint:
                'Update version to "$version+1" (or pass --build-number in CI).',
          ),
        );
      }
    }

    for (final pathDep in pubspec.pathDependencies) {
      final line = ProjectContext.findLine(
        pubspec.rawContent,
        RegExp('^\\s*${RegExp.escape(pathDep)}\\s*:'),
      );
      findings.add(
        Finding(
          ruleId: id,
          severity: Severity.error,
          title: 'Local path dependency in runtime dependencies',
          message:
              'Dependency "$pathDep" uses a local "path:" source, which can break '
              'CI builds and releases on other machines.',
          file: 'pubspec.yaml',
          line: line,
          hint:
              'Publish "$pathDep" or switch to a versioned pub/git dependency.',
        ),
      );
    }

    for (final gitDep in pubspec.gitDependencies) {
      final line = ProjectContext.findLine(
        pubspec.rawContent,
        RegExp('^\\s*${RegExp.escape(gitDep)}\\s*:'),
      );
      findings.add(
        Finding(
          ruleId: id,
          severity: Severity.info,
          title: 'Git dependency detected',
          message:
              'Dependency "$gitDep" points to a git repository. Ensure it is '
              'pinned to a commit ref or tag for reproducible release builds.',
          file: 'pubspec.yaml',
          line: line,
          hint: 'Specify a pinned "ref:" (commit SHA or tag) under git:.',
        ),
      );
    }

    return findings;
  }
}
