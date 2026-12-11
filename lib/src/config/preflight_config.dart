import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../core/severity.dart';

/// Configuration controlling enabled rules, severity overrides, and thresholds.
class PreflightConfig {
  /// Creates a [PreflightConfig].
  const PreflightConfig({
    this.disabledRules = const <String>{},
    this.onlyRules = const <String>{},
    this.severityOverrides = const <String, Severity>{},
    this.failOn = Severity.error,
    this.maxAssetSizeKb = 1024,
    this.minIosDeploymentTarget = '12.0',
    this.minAndroidSdk = 21,
    this.checkUnusedAssets = true,
  });

  /// Rule IDs explicitly disabled by configuration or CLI flags.
  final Set<String> disabledRules;

  /// When non-empty, only rules whose ID is in this set will run.
  final Set<String> onlyRules;

  /// Per-rule severity overrides keyed by rule ID.
  final Map<String, Severity> severityOverrides;

  /// Minimum severity that causes a non-zero CLI exit code.
  final Severity failOn;

  /// Asset file size threshold in KiB before a warning is emitted.
  final int maxAssetSizeKb;

  /// Minimum acceptable `IPHONEOS_DEPLOYMENT_TARGET` version string.
  final String minIosDeploymentTarget;

  /// Minimum acceptable Android `minSdk` / `minSdkVersion`.
  final int minAndroidSdk;

  /// Whether to scan `lib/` for unreferenced declared assets.
  final bool checkUnusedAssets;

  /// Loads `preflight.yaml` from [projectRoot] if present, returning defaults
  /// otherwise. Optionally loads an explicit [configPath].
  static PreflightConfig load(String projectRoot, {String? configPath}) {
    final file = configPath != null
        ? File(p.isAbsolute(configPath)
            ? configPath
            : p.join(projectRoot, configPath))
        : File(p.join(projectRoot, 'preflight.yaml'));

    if (!file.existsSync()) {
      if (configPath != null) {
        throw FileSystemException(
          'Configuration file not found',
          file.path,
        );
      }
      return const PreflightConfig();
    }

    final raw = loadYaml(file.readAsStringSync());
    if (raw == null) {
      return const PreflightConfig();
    }
    if (raw is! YamlMap) {
      throw const FormatException(
        'preflight.yaml root must be a YAML mapping.',
      );
    }

    final disabled = <String>{};
    final disabledNode = raw['ignore_rules'] ?? raw['disabled_rules'];
    if (disabledNode is YamlList) {
      for (final item in disabledNode) {
        if (item != null) {
          disabled.add(item.toString().trim());
        }
      }
    }

    final only = <String>{};
    final onlyNode = raw['only_rules'];
    if (onlyNode is YamlList) {
      for (final item in onlyNode) {
        if (item != null) {
          only.add(item.toString().trim());
        }
      }
    }

    final overrides = <String, Severity>{};
    final rulesNode = raw['rules'];
    if (rulesNode is YamlMap) {
      for (final entry in rulesNode.entries) {
        final key = entry.key.toString().trim();
        final value = entry.value;
        if (value is String) {
          if (value.trim().toLowerCase() == 'off' ||
              value.trim().toLowerCase() == 'ignore') {
            disabled.add(key);
          } else {
            overrides[key] = Severity.parse(value);
          }
        } else if (value is YamlMap) {
          final enabled = value['enabled'];
          if (enabled == false) {
            disabled.add(key);
          }
          final sev = value['severity'];
          if (sev is String) {
            overrides[key] = Severity.parse(sev);
          }
        }
      }
    }

    final failOnRaw = raw['fail_on'];
    final failOn =
        failOnRaw is String ? Severity.parse(failOnRaw) : Severity.error;

    final maxAssetSizeKb = _readInt(
      raw['max_asset_size_kb'],
      defaultValue: 1024,
      fieldName: 'max_asset_size_kb',
    );
    final minAndroidSdk = _readInt(
      raw['min_android_sdk'],
      defaultValue: 21,
      fieldName: 'min_android_sdk',
    );
    final minIosRaw = raw['min_ios_deployment_target'];
    final minIosDeploymentTarget =
        minIosRaw != null ? minIosRaw.toString().trim() : '12.0';

    final checkUnusedAssets = raw['check_unused_assets'] is bool
        ? raw['check_unused_assets'] as bool
        : true;

    return PreflightConfig(
      disabledRules: disabled,
      onlyRules: only,
      severityOverrides: overrides,
      failOn: failOn,
      maxAssetSizeKb: maxAssetSizeKb,
      minIosDeploymentTarget: minIosDeploymentTarget,
      minAndroidSdk: minAndroidSdk,
      checkUnusedAssets: checkUnusedAssets,
    );
  }

  /// Returns a merged configuration with CLI overrides applied.
  PreflightConfig mergeWith({
    Set<String>? extraDisabledRules,
    Set<String>? onlyRulesOverride,
    Severity? failOnOverride,
    int? maxAssetSizeKbOverride,
  }) {
    return PreflightConfig(
      disabledRules: <String>{...disabledRules, ...?extraDisabledRules},
      onlyRules: onlyRulesOverride != null && onlyRulesOverride.isNotEmpty
          ? onlyRulesOverride
          : onlyRules,
      severityOverrides: severityOverrides,
      failOn: failOnOverride ?? failOn,
      maxAssetSizeKb: maxAssetSizeKbOverride ?? maxAssetSizeKb,
      minIosDeploymentTarget: minIosDeploymentTarget,
      minAndroidSdk: minAndroidSdk,
      checkUnusedAssets: checkUnusedAssets,
    );
  }

  static int _readInt(
    Object? value, {
    required int defaultValue,
    required String fieldName,
  }) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    throw FormatException('"$fieldName" in preflight.yaml must be an integer.');
  }
}
