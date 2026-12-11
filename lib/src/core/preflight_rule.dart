import 'finding.dart';
import 'project_context.dart';
import 'severity.dart';

/// Contract implemented by every pre-flight check.
///
/// External contributors can add new checks by subclassing [PreflightRule],
/// registering the instance in `rule_registry.dart`, and adding unit tests.
abstract class PreflightRule {
  /// Creates a [PreflightRule].
  const PreflightRule();

  /// Unique kebab-case rule identifier (e.g. `ios-privacy-manifest`).
  String get id;

  /// Human-readable rule name shown in reports and documentation.
  String get name;

  /// Short explanation of what the rule verifies and why it matters.
  String get description;

  /// Logical grouping such as `ios`, `android`, `pubspec`, `assets`, or `security`.
  String get category;

  /// Default severity emitted when no override is configured.
  Severity get defaultSeverity;

  /// Executes the check against [context] and returns zero or more findings.
  List<Finding> run(ProjectContext context);
}
