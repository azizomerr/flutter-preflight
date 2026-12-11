import 'dart:convert';

import '../core/preflight_rule.dart';
import '../core/preflight_runner.dart';
import '../core/severity.dart';
import 'reporter.dart';

/// Emits SARIF v2.1.0 JSON for GitHub Code Scanning (`upload-sarif`).
class SarifReporter extends Reporter {
  /// Creates a [SarifReporter].
  const SarifReporter({
    required this.rules,
    this.toolVersion = '0.1.0',
  });

  /// Rule catalog embedded in SARIF `tool.driver.rules`.
  final List<PreflightRule> rules;

  /// Tool semantic version string.
  final String toolVersion;

  @override
  String format(PreflightReport report) {
    final sarif = <String, Object?>{
      r'$schema':
          'https://raw.githubusercontent.com/oasis-tcs/sarif-spec/main/sarif-2.1/schema/sarif-schema-2.1.0.json',
      'version': '2.1.0',
      'runs': <Map<String, Object?>>[
        <String, Object?>{
          'tool': <String, Object?>{
            'driver': <String, Object?>{
              'name': 'flutter_preflight',
              'version': toolVersion,
              'informationUri':
                  'https://github.com/azizomerr/flutter-preflight',
              'rules': rules
                  .map(
                    (r) => <String, Object?>{
                      'id': r.id,
                      'name': r.name,
                      'shortDescription': <String, String>{'text': r.name},
                      'fullDescription': <String, String>{
                        'text': r.description,
                      },
                      'defaultConfiguration': <String, String>{
                        'level': _sarifLevel(r.defaultSeverity),
                      },
                    },
                  )
                  .toList(growable: false),
            },
          },
          'results': report.findings
              .map(
                (f) => <String, Object?>{
                  'ruleId': f.ruleId,
                  'level': _sarifLevel(f.severity),
                  'message': <String, String>{
                    'text': f.hint != null
                        ? '${f.message} Hint: ${f.hint}'
                        : f.message,
                  },
                  if (f.file != null)
                    'locations': <Map<String, Object?>>[
                      <String, Object?>{
                        'physicalLocation': <String, Object?>{
                          'artifactLocation': <String, String>{'uri': f.file!},
                          if (f.line != null)
                            'region': <String, int>{'startLine': f.line!},
                        },
                      },
                    ],
                },
              )
              .toList(growable: false),
        },
      ],
    };

    return '${const JsonEncoder.withIndent('  ').convert(sarif)}\n';
  }

  static String _sarifLevel(Severity severity) {
    return switch (severity) {
      Severity.error => 'error',
      Severity.warning => 'warning',
      Severity.info => 'note',
    };
  }
}
