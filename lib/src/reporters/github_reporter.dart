import '../core/preflight_runner.dart';
import '../core/severity.dart';
import 'reporter.dart';

/// Emits GitHub Actions workflow annotations (`::error`, `::warning`, `::notice`).
class GithubReporter extends Reporter {
  /// Creates a [GithubReporter].
  const GithubReporter();

  @override
  String format(PreflightReport report) {
    final buf = StringBuffer();

    for (final finding in report.findings) {
      final level = switch (finding.severity) {
        Severity.error => 'error',
        Severity.warning => 'warning',
        Severity.info => 'notice',
      };

      final props = <String>[
        if (finding.file != null) 'file=${_escapeProperty(finding.file!)}',
        if (finding.line != null) 'line=${finding.line}',
        'title=${_escapeProperty('${finding.ruleId}: ${finding.title}')}',
      ];

      final body = finding.hint != null
          ? '${finding.message} Hint: ${finding.hint}'
          : finding.message;

      buf.writeln('::$level ${props.join(',')}::${_escapeData(body)}');
    }

    buf.writeln(
      '::notice title=flutter_preflight summary::'
      '${report.errorCount} error(s), ${report.warningCount} warning(s), '
      '${report.infoCount} info across ${report.executedRuleIds.length} rules.',
    );

    return buf.toString();
  }

  /// Renders a Markdown summary suitable for `$GITHUB_STEP_SUMMARY`.
  static String formatMarkdownSummary(PreflightReport report) {
    final buf = StringBuffer();
    buf.writeln('## flutter_preflight Report');
    buf.writeln();
    buf.writeln(
      '| Errors | Warnings | Info | Rules Executed | Duration |',
    );
    buf.writeln('| ---: | ---: | ---: | ---: | ---: |');
    buf.writeln(
      '| ${report.errorCount} | ${report.warningCount} | '
      '${report.infoCount} | ${report.executedRuleIds.length} | '
      '${report.duration.inMilliseconds}ms |',
    );
    buf.writeln();

    if (report.findings.isEmpty) {
      buf.writeln('All pre-flight checks passed with no findings.');
      return buf.toString();
    }

    buf.writeln('| Severity | Rule | File | Message |');
    buf.writeln('| --- | --- | --- | --- |');
    for (final f in report.findings) {
      final loc = f.file == null
          ? '-'
          : f.line != null
              ? '`${f.file}:${f.line}`'
              : '`${f.file}`';
      final msg = f.message.replaceAll('|', r'\|').replaceAll('\n', ' ');
      buf.writeln('| `${f.severity.name}` | `${f.ruleId}` | $loc | $msg |');
    }
    return buf.toString();
  }

  static String _escapeData(String value) => value
      .replaceAll('%', '%25')
      .replaceAll('\r', '%0D')
      .replaceAll('\n', '%0A');

  static String _escapeProperty(String value) =>
      _escapeData(value).replaceAll(':', '%3A').replaceAll(',', '%2C');
}
