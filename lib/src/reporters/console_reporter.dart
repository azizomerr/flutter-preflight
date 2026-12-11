import '../core/preflight_runner.dart';
import '../core/severity.dart';
import 'reporter.dart';

/// Human-friendly terminal reporter with optional ANSI color support.
class ConsoleReporter extends Reporter {
  /// Creates a [ConsoleReporter].
  const ConsoleReporter({this.useColor = true});

  /// Whether ANSI escape codes should colorize severity labels.
  final bool useColor;

  @override
  String format(PreflightReport report) {
    final buf = StringBuffer();
    buf.writeln('flutter_preflight report (${report.projectPath})');
    buf.writeln('-' * 60);

    if (report.findings.isEmpty) {
      final ok = _colorize('PASS', _ansiGreen);
      buf.writeln('$ok No pre-flight issues found across '
          '${report.executedRuleIds.length} rules '
          '(${report.duration.inMilliseconds}ms).');
      return buf.toString();
    }

    for (final finding in report.findings) {
      final badge = switch (finding.severity) {
        Severity.error => _colorize('[ERROR]', _ansiRed),
        Severity.warning => _colorize('[WARN ]', _ansiYellow),
        Severity.info => _colorize('[INFO ]', _ansiCyan),
      };

      final location = finding.file != null
          ? finding.line != null
              ? ' (${finding.file}:${finding.line})'
              : ' (${finding.file})'
          : '';

      buf.writeln('$badge ${finding.ruleId}$location: ${finding.title}');
      buf.writeln('        ${finding.message}');
      if (finding.hint != null) {
        buf.writeln('        Hint: ${finding.hint}');
      }
      buf.writeln();
    }

    buf.writeln(
      'Summary: ${report.errorCount} error(s), '
      '${report.warningCount} warning(s), '
      '${report.infoCount} info '
      '(${report.executedRuleIds.length} rules ran in '
      '${report.duration.inMilliseconds}ms).',
    );

    return buf.toString();
  }

  String _colorize(String text, String code) {
    if (!useColor) return text;
    return '$code$text$_ansiReset';
  }

  static const String _ansiReset = '\x1B[0m';
  static const String _ansiRed = '\x1B[31m';
  static const String _ansiYellow = '\x1B[33m';
  static const String _ansiGreen = '\x1B[32m';
  static const String _ansiCyan = '\x1B[36m';
}
