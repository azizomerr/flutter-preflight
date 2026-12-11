import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../bin/flutter_preflight.dart' as cli;
import 'fixtures/test_project_builder.dart';

void main() {
  group('CLI integration', () {
    late TestProjectBuilder builder;

    setUp(() {
      builder = TestProjectBuilder();
    });

    tearDown(() {
      builder.dispose();
    });

    test('returns 0 on clean project and writes JSON report file', () async {
      builder.seedValidFlutterApp();
      final outPath = p.join(builder.path, 'build', 'report.json');

      final exitCode = await cli.main(<String>[
        '--format=json',
        '--output=$outPath',
        builder.path,
      ]);

      expect(exitCode, equals(0));
      final jsonFile = File(outPath);
      expect(jsonFile.existsSync(), isTrue);
      final decoded =
          jsonDecode(jsonFile.readAsStringSync()) as Map<String, Object?>;
      expect((decoded['summary'] as Map<String, Object?>)['total'], equals(0));
    });

    test('returns 1 when error finding exceeds --fail-on=error', () async {
      builder.seedValidFlutterApp(extraDeps: '  camera: ^0.11.0');
      final outPath = p.join(builder.path, 'report.sarif');

      final exitCode = await cli.main(<String>[
        '--format=sarif',
        '--fail-on=error',
        '--output=$outPath',
        builder.path,
      ]);

      expect(exitCode, equals(1));
      expect(File(outPath).existsSync(), isTrue);
    });

    test('returns 0 when --fail-on=none is passed', () async {
      builder.seedValidFlutterApp(extraDeps: '  camera: ^0.11.0');

      final exitCode = await cli.main(<String>[
        '--format=json',
        '--fail-on=none',
        '--output=${p.join(builder.path, 'out.json')}',
        builder.path,
      ]);

      expect(exitCode, equals(0));
    });

    test('returns 2 when target directory does not exist', () async {
      final exitCode = await cli.main(<String>[
        p.join(builder.path, 'non_existent_dir'),
      ]);
      expect(exitCode, equals(2));
    });
  });
}
