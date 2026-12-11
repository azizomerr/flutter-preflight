/// Severity level for a pre-flight finding.
enum Severity {
  /// Critical issue likely to cause App Store / Play Store rejection or a leak.
  error('error', 2),

  /// Potential issue or misconfiguration that should be reviewed before release.
  warning('warning', 1),

  /// Advisory best-practice recommendation.
  info('info', 0);

  const Severity(this.name, this.rank);

  /// Lowercase canonical name used in CLI flags, config, and JSON output.
  final String name;

  /// Numeric weight used when comparing against `--fail-on`.
  final int rank;

  /// Parses a severity name (case-insensitive), throwing [FormatException]
  /// if [value] does not match a known severity.
  static Severity parse(String value) {
    final normalized = value.trim().toLowerCase();
    for (final severity in values) {
      if (severity.name == normalized) {
        return severity;
      }
    }
    throw FormatException(
      'Unknown severity "$value". Expected one of: error, warning, info.',
    );
  }
}
