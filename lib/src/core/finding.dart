import 'severity.dart';

/// A single actionable issue discovered by a [PreflightRule].
class Finding {
  /// Creates an immutable [Finding].
  const Finding({
    required this.ruleId,
    required this.severity,
    required this.title,
    required this.message,
    this.file,
    this.line,
    this.hint,
  });

  /// Stable identifier of the rule that emitted this finding.
  final String ruleId;

  /// Effective severity (after any user configuration override).
  final Severity severity;

  /// Short human-readable summary of the issue.
  final String title;

  /// Detailed explanation of what failed or needs attention.
  final String message;

  /// Project-relative POSIX path to the relevant file, if applicable.
  final String? file;

  /// 1-based line number in [file], if known.
  final int? line;

  /// Concrete remediation guidance for the developer.
  final String? hint;

  /// Returns a copy of this finding with an overridden [severity].
  Finding copyWith({Severity? severity}) {
    return Finding(
      ruleId: ruleId,
      severity: severity ?? this.severity,
      title: title,
      message: message,
      file: file,
      line: line,
      hint: hint,
    );
  }

  /// Serializes this finding to a JSON-compatible map.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'ruleId': ruleId,
      'severity': severity.name,
      'title': title,
      'message': message,
      if (file != null) 'file': file,
      if (line != null) 'line': line,
      if (hint != null) 'hint': hint,
    };
  }
}
