import '../config/preflight_config.dart';
import 'finding.dart';
import 'preflight_rule.dart';
import 'project_context.dart';
import 'severity.dart';

/// Aggregated result of a pre-flight check run.
class PreflightReport {
  /// Creates a [PreflightReport].
  const PreflightReport({
    required this.projectPath,
    required this.findings,
    required this.executedRuleIds,
    required this.skippedRuleIds,
    required this.duration,
  });

  /// Root path of the inspected project.
  final String projectPath;

  /// All findings ordered by severity (errors first) then file/rule.
  final List<Finding> findings;

  /// Rule IDs that ran during this execution.
  final List<String> executedRuleIds;

  /// Rule IDs skipped due to configuration or CLI filters.
  final List<String> skippedRuleIds;

  /// Elapsed wall-clock duration of the run.
  final Duration duration;

  /// Count of findings at [Severity.error].
  int get errorCount => countBySeverity(Severity.error);

  /// Count of findings at [Severity.warning].
  int get warningCount => countBySeverity(Severity.warning);

  /// Count of findings at [Severity.info].
  int get infoCount => countBySeverity(Severity.info);

  /// Returns the number of findings matching [severity].
  int countBySeverity(Severity severity) =>
      findings.where((f) => f.severity == severity).length;

  /// Returns `true` if any finding meets or exceeds [failOn].
  bool hasFailuresAtOrAbove(Severity failOn) =>
      findings.any((f) => f.severity.rank >= failOn.rank);

  /// Serializes the report to a JSON-compatible map.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'projectPath': projectPath,
      'durationMs': duration.inMilliseconds,
      'summary': <String, int>{
        'total': findings.length,
        'errors': errorCount,
        'warnings': warningCount,
        'info': infoCount,
        'rulesExecuted': executedRuleIds.length,
        'rulesSkipped': skippedRuleIds.length,
      },
      'executedRules': executedRuleIds,
      'skippedRules': skippedRuleIds,
      'findings': findings.map((f) => f.toJson()).toList(growable: false),
    };
  }
}

/// Runs a set of [PreflightRule] checks against a project directory.
class PreflightRunner {
  /// Creates a [PreflightRunner] for [rules].
  const PreflightRunner({required this.rules});

  /// Rules evaluated by this runner.
  final List<PreflightRule> rules;

  /// Inspects [projectPath] using [config] and returns a [PreflightReport].
  PreflightReport run(String projectPath, {PreflightConfig? config}) {
    final stopwatch = Stopwatch()..start();
    final effectiveConfig = config ?? PreflightConfig.load(projectPath);
    final context = ProjectContext.load(projectPath, effectiveConfig);

    final executed = <String>[];
    final skipped = <String>[];
    final allFindings = <Finding>[];

    for (final rule in rules) {
      if (!_shouldRun(rule, effectiveConfig)) {
        skipped.add(rule.id);
        continue;
      }

      executed.add(rule.id);
      final overrideSeverity = effectiveConfig.severityOverrides[rule.id];
      final ruleFindings = rule.run(context);
      for (final finding in ruleFindings) {
        allFindings.add(
          overrideSeverity != null
              ? finding.copyWith(severity: overrideSeverity)
              : finding,
        );
      }
    }

    allFindings.sort((a, b) {
      final sevCmp = b.severity.rank.compareTo(a.severity.rank);
      if (sevCmp != 0) return sevCmp;
      final fileCmp = (a.file ?? '').compareTo(b.file ?? '');
      if (fileCmp != 0) return fileCmp;
      return a.ruleId.compareTo(b.ruleId);
    });

    stopwatch.stop();
    return PreflightReport(
      projectPath: context.rootDir.path,
      findings: List<Finding>.unmodifiable(allFindings),
      executedRuleIds: List<String>.unmodifiable(executed),
      skippedRuleIds: List<String>.unmodifiable(skipped),
      duration: stopwatch.elapsed,
    );
  }

  static bool _shouldRun(PreflightRule rule, PreflightConfig config) {
    if (config.disabledRules.contains(rule.id)) {
      return false;
    }
    if (config.onlyRules.isNotEmpty && !config.onlyRules.contains(rule.id)) {
      return false;
    }
    return true;
  }
}
