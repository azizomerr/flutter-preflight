import '../core/finding.dart';
import '../core/preflight_rule.dart';
import '../core/project_context.dart';
import '../core/severity.dart';

/// Verifies iOS deployment target consistency across Podfile and Xcode project.
class IosDeploymentTargetRule extends PreflightRule {
  /// Creates an [IosDeploymentTargetRule].
  const IosDeploymentTargetRule();

  static final RegExp _podfilePlatform = RegExp(
    r"^\s*platform\s*:ios\s*,\s*'([0-9]+(?:\.[0-9]+)*)'",
    multiLine: true,
  );
  static final RegExp _pbxprojTarget = RegExp(
    r'IPHONEOS_DEPLOYMENT_TARGET\s*=\s*([0-9]+(?:\.[0-9]+)*)\s*;',
  );

  @override
  String get id => 'ios-deployment-target';

  @override
  String get name => 'iOS Deployment Target';

  @override
  String get description =>
      'Checks that Podfile and Xcode project.pbxproj declare compatible '
      'IPHONEOS_DEPLOYMENT_TARGET values meeting the configured minimum.';

  @override
  String get category => 'ios';

  @override
  Severity get defaultSeverity => Severity.warning;

  @override
  List<Finding> run(ProjectContext context) {
    final iosDir = context.directory('ios');
    if (!iosDir.existsSync()) {
      return const <Finding>[];
    }

    final findings = <Finding>[];
    final minVersion = _Version.tryParse(context.config.minIosDeploymentTarget);

    String? podfileTarget;
    final podfile = context.file('ios/Podfile');
    if (podfile.existsSync()) {
      final podContent = podfile.readAsStringSync();
      final match = _podfilePlatform.firstMatch(podContent);
      if (match == null) {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.info,
            title: 'Podfile does not uncomment platform :ios',
            message:
                'ios/Podfile does not explicitly specify an active "platform :ios" '
                'target, which can cause CocoaPods minimum target mismatches.',
            file: 'ios/Podfile',
            hint:
                "Set platform :ios, '${context.config.minIosDeploymentTarget}' "
                'in ios/Podfile.',
          ),
        );
      } else {
        podfileTarget = match.group(1);
        final parsed = _Version.tryParse(podfileTarget!);
        if (parsed != null && minVersion != null && parsed < minVersion) {
          findings.add(
            Finding(
              ruleId: id,
              severity: Severity.warning,
              title: 'Podfile iOS target below minimum',
              message:
                  'ios/Podfile targets iOS $podfileTarget, which is lower than '
                  'the configured minimum (${context.config.minIosDeploymentTarget}).',
              file: 'ios/Podfile',
              line: ProjectContext.findLine(podContent, _podfilePlatform),
              hint:
                  "Update ios/Podfile to at least platform :ios, '${context.config.minIosDeploymentTarget}'.",
            ),
          );
        }
      }
    }

    final pbxproj = context.file('ios/Runner.xcodeproj/project.pbxproj');
    if (pbxproj.existsSync()) {
      final pbxContent = pbxproj.readAsStringSync();
      final targets =
          _pbxprojTarget.allMatches(pbxContent).map((m) => m.group(1)!).toSet();

      if (targets.length > 1) {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.warning,
            title: 'Inconsistent Xcode IPHONEOS_DEPLOYMENT_TARGET',
            message:
                'project.pbxproj defines multiple deployment targets across build '
                'configurations: ${targets.join(', ')}.',
            file: 'ios/Runner.xcodeproj/project.pbxproj',
            line: ProjectContext.findLine(pbxContent, _pbxprojTarget),
            hint:
                'Align Debug, Release, and Profile configurations to one target.',
          ),
        );
      }

      for (final target in targets) {
        final parsed = _Version.tryParse(target);
        if (parsed != null && minVersion != null && parsed < minVersion) {
          findings.add(
            Finding(
              ruleId: id,
              severity: Severity.warning,
              title: 'Xcode deployment target below minimum',
              message: 'IPHONEOS_DEPLOYMENT_TARGET is set to $target in '
                  'project.pbxproj (minimum: ${context.config.minIosDeploymentTarget}).',
              file: 'ios/Runner.xcodeproj/project.pbxproj',
              line: ProjectContext.findLine(pbxContent, _pbxprojTarget),
              hint: 'Raise IPHONEOS_DEPLOYMENT_TARGET to at least '
                  '${context.config.minIosDeploymentTarget}.',
            ),
          );
        }

        if (podfileTarget != null &&
            _Version.tryParse(target) != _Version.tryParse(podfileTarget)) {
          findings.add(
            Finding(
              ruleId: id,
              severity: Severity.warning,
              title: 'Podfile and Xcode deployment target mismatch',
              message:
                  'ios/Podfile targets iOS $podfileTarget while project.pbxproj '
                  'sets IPHONEOS_DEPLOYMENT_TARGET = $target.',
              file: 'ios/Podfile',
              hint:
                  'Use the same iOS version in both Podfile and project.pbxproj.',
            ),
          );
        }
      }
    }

    return findings;
  }
}

class _Version implements Comparable<_Version> {
  const _Version(this.major, this.minor);

  final int major;
  final int minor;

  static _Version? tryParse(String raw) {
    final parts = raw.trim().split('.');
    if (parts.isEmpty) return null;
    final major = int.tryParse(parts[0]);
    final minor = parts.length > 1 ? int.tryParse(parts[1]) : 0;
    if (major == null || minor == null) return null;
    return _Version(major, minor);
  }

  @override
  int compareTo(_Version other) {
    final majorCmp = major.compareTo(other.major);
    return majorCmp != 0 ? majorCmp : minor.compareTo(other.minor);
  }

  bool operator <(_Version other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) =>
      other is _Version && major == other.major && minor == other.minor;

  @override
  int get hashCode => Object.hash(major, minor);
}
