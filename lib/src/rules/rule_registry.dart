import '../core/preflight_rule.dart';
import 'android_release_checks_rule.dart';
import 'ios_deployment_target_rule.dart';
import 'ios_plist_permissions_rule.dart';
import 'ios_privacy_manifest_rule.dart';
import 'pubspec_version_rule.dart';
import 'secret_leak_rule.dart';
import 'unused_large_assets_rule.dart';
import 'web_pwa_manifest_rule.dart';

/// Registry of all built-in pre-flight rules.
class RuleRegistry {
  RuleRegistry._();

  /// Ordered list of all built-in rules.
  static const List<PreflightRule> allRules = <PreflightRule>[
    PubspecVersionRule(),
    IosPlistPermissionsRule(),
    IosPrivacyManifestRule(),
    IosDeploymentTargetRule(),
    AndroidReleaseChecksRule(),
    UnusedLargeAssetsRule(),
    SecretLeakRule(),
    WebPwaManifestRule(),
  ];

  /// Looks up a rule by its [id], returning `null` if unknown.
  static PreflightRule? byId(String id) {
    for (final rule in allRules) {
      if (rule.id == id) return rule;
    }
    return null;
  }
}
