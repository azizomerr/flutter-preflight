/// Pre-flight release verifier library for Flutter, iOS, and Android apps.
library;

export 'src/config/preflight_config.dart';
export 'src/core/finding.dart';
export 'src/core/preflight_rule.dart';
export 'src/core/preflight_runner.dart';
export 'src/core/project_context.dart';
export 'src/core/severity.dart';
export 'src/parsers/plist_parser.dart';
export 'src/parsers/pubspec_parser.dart';
export 'src/reporters/console_reporter.dart';
export 'src/reporters/github_reporter.dart';
export 'src/reporters/json_reporter.dart';
export 'src/reporters/reporter.dart';
export 'src/reporters/sarif_reporter.dart';
export 'src/rules/android_release_checks_rule.dart';
export 'src/rules/ios_deployment_target_rule.dart';
export 'src/rules/ios_plist_permissions_rule.dart';
export 'src/rules/ios_privacy_manifest_rule.dart';
export 'src/rules/pubspec_version_rule.dart';
export 'src/rules/rule_registry.dart';
export 'src/rules/secret_leak_rule.dart';
export 'src/rules/unused_large_assets_rule.dart';
export 'src/rules/web_pwa_manifest_rule.dart';
