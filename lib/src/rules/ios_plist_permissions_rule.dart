import '../core/finding.dart';
import '../core/preflight_rule.dart';
import '../core/project_context.dart';
import '../core/severity.dart';
import '../parsers/plist_parser.dart';

class _PermissionRequirement {
  const _PermissionRequirement({
    required this.plistKey,
    required this.reason,
  });

  final String plistKey;
  final String reason;
}

/// Cross-checks Flutter dependencies against iOS `Info.plist` usage strings.
class IosPlistPermissionsRule extends PreflightRule {
  /// Creates an [IosPlistPermissionsRule].
  const IosPlistPermissionsRule();

  static const Map<String, List<_PermissionRequirement>> _packageRequirements =
      <String, List<_PermissionRequirement>>{
    'camera': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSCameraUsageDescription',
        reason: 'Required when accessing the device camera.',
      ),
    ],
    'mobile_scanner': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSCameraUsageDescription',
        reason: 'Required for camera barcode/QR scanning.',
      ),
    ],
    'qr_code_scanner': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSCameraUsageDescription',
        reason: 'Required for camera QR scanning.',
      ),
    ],
    'image_picker': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSPhotoLibraryUsageDescription',
        reason: 'Required when picking media from the Photo Library.',
      ),
      _PermissionRequirement(
        plistKey: 'NSCameraUsageDescription',
        reason: 'Required if ImageSource.camera is used.',
      ),
    ],
    'geolocator': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSLocationWhenInUseUsageDescription',
        reason: 'Required for foreground location access.',
      ),
    ],
    'location': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSLocationWhenInUseUsageDescription',
        reason: 'Required for location services.',
      ),
    ],
    'local_auth': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSFaceIDUsageDescription',
        reason: 'Required on Face ID devices for biometric authentication.',
      ),
    ],
    'record': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSMicrophoneUsageDescription',
        reason: 'Required for audio recording.',
      ),
    ],
    'speech_to_text': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSMicrophoneUsageDescription',
        reason: 'Required for microphone capture.',
      ),
      _PermissionRequirement(
        plistKey: 'NSSpeechRecognitionUsageDescription',
        reason: 'Required for iOS Speech Recognition.',
      ),
    ],
    'flutter_blue_plus': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSBluetoothAlwaysUsageDescription',
        reason: 'Required on iOS 13+ for Bluetooth Low Energy.',
      ),
    ],
    'flutter_reactive_ble': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSBluetoothAlwaysUsageDescription',
        reason: 'Required on iOS 13+ for Bluetooth Low Energy.',
      ),
    ],
    'flutter_contacts': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSContactsUsageDescription',
        reason: 'Required when reading or writing device contacts.',
      ),
    ],
    'contacts_service': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSContactsUsageDescription',
        reason: 'Required when reading device contacts.',
      ),
    ],
    'health': <_PermissionRequirement>[
      _PermissionRequirement(
        plistKey: 'NSHealthShareUsageDescription',
        reason: 'Required to read HealthKit data.',
      ),
      _PermissionRequirement(
        plistKey: 'NSHealthUpdateUsageDescription',
        reason: 'Required to write HealthKit data.',
      ),
    ],
  };

  static final Set<String> _placeholderValues = <String>{
    'todo',
    'placeholder',
    'description',
    r'$(product_name)',
  };

  @override
  String get id => 'ios-plist-permissions';

  @override
  String get name => 'iOS Info.plist Permissions';

  @override
  String get description =>
      'Ensures Info.plist declares non-empty NS*UsageDescription keys for '
      'permission-sensitive Flutter packages.';

  @override
  String get category => 'ios';

  @override
  Severity get defaultSeverity => Severity.error;

  @override
  List<Finding> run(ProjectContext context) {
    final iosDir = context.directory('ios');
    if (!iosDir.existsSync()) {
      return const <Finding>[];
    }

    const relativePath = 'ios/Runner/Info.plist';
    final infoPlist = context.file(relativePath);
    if (!infoPlist.existsSync()) {
      return <Finding>[
        Finding(
          ruleId: id,
          severity: Severity.error,
          title: 'Missing ios/Runner/Info.plist',
          message: 'iOS directory exists but ios/Runner/Info.plist is missing.',
          file: relativePath,
          hint: 'Restore ios/Runner/Info.plist for the Runner Xcode target.',
        ),
      ];
    }

    final content = infoPlist.readAsStringSync();
    final Map<String, Object?> plist;
    try {
      plist = PlistParser.parseDict(content);
    } on FormatException catch (e) {
      return <Finding>[
        Finding(
          ruleId: id,
          severity: Severity.error,
          title: 'Malformed Info.plist',
          message: 'Failed to parse $relativePath: ${e.message}',
          file: relativePath,
          hint: 'Fix the XML syntax error in Info.plist.',
        ),
      ];
    }

    final findings = <Finding>[];

    for (final entry in plist.entries) {
      if (entry.key.startsWith('NS') &&
          entry.key.endsWith('UsageDescription')) {
        final rawValue = entry.value?.toString().trim() ?? '';
        if (rawValue.isEmpty ||
            _placeholderValues.contains(rawValue.toLowerCase())) {
          findings.add(
            Finding(
              ruleId: id,
              severity: Severity.error,
              title: 'Empty or placeholder usage description',
              message:
                  'Key "${entry.key}" in Info.plist has an empty or placeholder '
                  'value ("$rawValue"). App Store Connect rejects non-descriptive '
                  'purpose strings.',
              file: relativePath,
              line: PlistParser.lineOfKey(content, entry.key),
              hint: 'Write a user-facing explanation describing why your app '
                  'needs this permission.',
            ),
          );
        }
      }
    }

    final deps = context.pubspec?.dependencies ?? const <String>{};
    final reportedKeys = <String>{};

    for (final dep in deps) {
      final reqs = _packageRequirements[dep];
      if (reqs == null) continue;
      for (final req in reqs) {
        if (!plist.containsKey(req.plistKey) &&
            reportedKeys.add('$dep:${req.plistKey}')) {
          findings.add(
            Finding(
              ruleId: id,
              severity: Severity.error,
              title: 'Missing ${req.plistKey} for package "$dep"',
              message:
                  'pubspec.yaml depends on "$dep", but $relativePath does not '
                  'declare "${req.plistKey}". ${req.reason}',
              file: relativePath,
              hint:
                  'Add <key>${req.plistKey}</key><string>Explain why your app '
                  'uses this feature.</string> to $relativePath.',
            ),
          );
        }
      }
    }

    return findings;
  }
}
