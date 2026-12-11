import '../core/finding.dart';
import '../core/preflight_rule.dart';
import '../core/project_context.dart';
import '../core/severity.dart';
import '../parsers/plist_parser.dart';

/// Validates Apple's iOS Privacy Manifest (`PrivacyInfo.xcprivacy`).
class IosPrivacyManifestRule extends PreflightRule {
  /// Creates an [IosPrivacyManifestRule].
  const IosPrivacyManifestRule();

  @override
  String get id => 'ios-privacy-manifest';

  @override
  String get name => 'iOS Privacy Manifest';

  @override
  String get description =>
      'Verifies that ios/Runner/PrivacyInfo.xcprivacy exists and declares '
      'valid Required Reason API entries when present.';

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

    final runnerManifest = context.file('ios/Runner/PrivacyInfo.xcprivacy');
    if (!runnerManifest.existsSync()) {
      return <Finding>[
        Finding(
          ruleId: id,
          severity: Severity.warning,
          title: 'Missing iOS PrivacyInfo.xcprivacy',
          message:
              'ios/Runner/PrivacyInfo.xcprivacy was not found. Apple requires a '
              'Privacy Manifest for apps using Required Reason APIs or tracking.',
          file: 'ios/Runner/PrivacyInfo.xcprivacy',
          hint: 'Add ios/Runner/PrivacyInfo.xcprivacy and include it in your '
              'Xcode Runner target.',
        ),
      ];
    }

    const relativePath = 'ios/Runner/PrivacyInfo.xcprivacy';
    final content = runnerManifest.readAsStringSync();
    final Map<String, Object?> dict;
    try {
      dict = PlistParser.parseDict(content);
    } on FormatException catch (e) {
      return <Finding>[
        Finding(
          ruleId: id,
          severity: Severity.error,
          title: 'Malformed PrivacyInfo.xcprivacy',
          message: 'Failed to parse $relativePath: ${e.message}',
          file: relativePath,
          hint: 'Validate the XML property list syntax in Xcode or plutil.',
        ),
      ];
    }

    final findings = <Finding>[];

    if (!dict.containsKey('NSPrivacyTracking')) {
      findings.add(
        Finding(
          ruleId: id,
          severity: Severity.info,
          title: 'NSPrivacyTracking not explicitly declared',
          message:
              'PrivacyInfo.xcprivacy does not specify NSPrivacyTracking (boolean).',
          file: relativePath,
          hint: 'Declare <key>NSPrivacyTracking</key><false/> (or <true/>).',
        ),
      );
    }

    final apiTypes = dict['NSPrivacyAccessedAPITypes'];
    if (apiTypes != null) {
      if (apiTypes is! List<Object?>) {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.error,
            title: 'Invalid NSPrivacyAccessedAPITypes format',
            message:
                'NSPrivacyAccessedAPITypes must be an <array> of <dict> items.',
            file: relativePath,
            line: PlistParser.lineOfKey(content, 'NSPrivacyAccessedAPITypes'),
          ),
        );
      } else {
        for (var i = 0; i < apiTypes.length; i++) {
          final entry = apiTypes[i];
          if (entry is! Map<String, Object?>) {
            findings.add(
              Finding(
                ruleId: id,
                severity: Severity.error,
                title: 'Invalid Privacy API entry',
                message:
                    'NSPrivacyAccessedAPITypes[$i] must be a <dict> containing '
                    'NSPrivacyAccessedAPIType and NSPrivacyAccessedAPITypeReasons.',
                file: relativePath,
                line:
                    PlistParser.lineOfKey(content, 'NSPrivacyAccessedAPITypes'),
              ),
            );
            continue;
          }

          final apiType = entry['NSPrivacyAccessedAPIType']?.toString().trim();
          final reasons = entry['NSPrivacyAccessedAPITypeReasons'];
          if (apiType == null || apiType.isEmpty) {
            findings.add(
              Finding(
                ruleId: id,
                severity: Severity.error,
                title: 'Empty NSPrivacyAccessedAPIType',
                message: 'NSPrivacyAccessedAPITypes[$i] is missing a valid '
                    'NSPrivacyAccessedAPIType identifier.',
                file: relativePath,
                line:
                    PlistParser.lineOfKey(content, 'NSPrivacyAccessedAPIType'),
              ),
            );
          }
          if (reasons is! List<Object?> ||
              reasons.isEmpty ||
              reasons.every((r) => r == null || r.toString().trim().isEmpty)) {
            findings.add(
              Finding(
                ruleId: id,
                severity: Severity.error,
                title: 'Missing Required Reason codes',
                message: 'Entry "${apiType ?? 'index $i'}" has no '
                    'NSPrivacyAccessedAPITypeReasons codes (e.g. CA92.1, C617.1).',
                file: relativePath,
                line: PlistParser.lineOfKey(
                  content,
                  'NSPrivacyAccessedAPITypeReasons',
                ),
                hint: 'Add at least one Apple-approved reason code under '
                    'NSPrivacyAccessedAPITypeReasons.',
              ),
            );
          }
        }
      }
    }

    return findings;
  }
}
