import '../core/preflight_runner.dart';

/// Formats a [PreflightReport] for human or machine consumption.
abstract class Reporter {
  /// Creates a [Reporter].
  const Reporter();

  /// Renders [report] to a formatted string.
  String format(PreflightReport report);
}
