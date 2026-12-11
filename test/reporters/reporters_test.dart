import 'dart:convert';

import 'package:flutter_preflight/flutter_preflight.dart';
import 'package:test/test.dart';

void main() {
  group('Reporters', () {
    const sampleReport = PreflightReport(
      projectPath: '/tmp/sample_app',
      findings: <Finding>[
        Finding(
          ruleId: 'ios-plist-permissions',
          severity: Severity.error,
          title: 'Missing NSCameraUsageDescription',
          message: 'Camera package requires NSCameraUsageDescription.',
          file: 'ios/Runner/Info.plist',
          line: 12,
          hint: 'Add NSCameraUsageDescription to Info.plist.',
        ),
      ],
      executedRuleIds: <String>['ios-plist-permissions'],
      skippedRuleIds: <String>[],
      duration: Duration(milliseconds: 14),
    );

    test('JsonReporter produces valid JSON with summary and findings', () {
      final raw = const JsonReporter().format(sampleReport);
      final decoded = jsonDecode(raw) as Map<String, Object?>;
      final summary = decoded['summary'] as Map<String, Object?>;

      expect(summary['errors'], equals(1));
      expect(summary['total'], equals(1));
      expect((decoded['findings'] as List<Object?>), hasLength(1));
    });

    test('GithubReporter emits workflow annotation syntax', () {
      final raw = const GithubReporter().format(sampleReport);
      expect(
        raw,
        contains(
          '::error file=ios/Runner/Info.plist,line=12,'
          'title=ios-plist-permissions%3A Missing NSCameraUsageDescription::',
        ),
      );
    });

    test('SarifReporter produces SARIF v2.1.0 schema output', () {
      final raw = const SarifReporter(
        rules: RuleRegistry.allRules,
      ).format(sampleReport);
      final decoded = jsonDecode(raw) as Map<String, Object?>;

      expect(decoded['version'], equals('2.1.0'));
      final runs = decoded['runs'] as List<Object?>;
      final run = runs.first as Map<String, Object?>;
      final results = run['results'] as List<Object?>;
      expect(results, hasLength(1));
    });
  });
}
