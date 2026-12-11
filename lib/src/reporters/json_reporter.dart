import 'dart:convert';

import '../core/preflight_runner.dart';
import 'reporter.dart';

/// Machine-readable JSON reporter.
class JsonReporter extends Reporter {
  /// Creates a [JsonReporter].
  const JsonReporter({this.pretty = true});

  /// Whether to indent JSON output for readability.
  final bool pretty;

  @override
  String format(PreflightReport report) {
    final encoder =
        pretty ? const JsonEncoder.withIndent('  ') : const JsonEncoder();
    return '${encoder.convert(report.toJson())}\n';
  }
}
