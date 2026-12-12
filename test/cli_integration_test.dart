import 'dart:convert';
import 'dart:io';

import 'package:flutter_preflight/flutter_preflight.dart';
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

    test('--init writes a documented configuration with default thresholds',
        () async {
      expect(await cli.runCli(['--init', builder.path]), 0);
      final text =
          File(p.join(builder.path, 'preflight.yaml')).readAsStringSync();
      expect(text, contains('#'));
      const defaults = PreflightConfig();
      final config = PreflightConfig.load(builder.path);
      expect(config.failOn, defaults.failOn);
      expect(config.maxAssetSizeKb, defaults.maxAssetSizeKb);
      expect(config.minIosDeploymentTarget, defaults.minIosDeploymentTarget);
      expect(config.minAndroidSdk, defaults.minAndroidSdk);
      expect(config.checkUnusedAssets, defaults.checkUnusedAssets);
    });

    test('--init preserves an existing file unless --force is passed',
        () async {
      final file = File(p.join(builder.path, 'preflight.yaml'));
      const original = 'fail_on: warning';
      file.writeAsStringSync(original);
      final result = await Process.run(Platform.resolvedExecutable, [
        'bin/flutter_preflight.dart',
        '--init',
        builder.path,
      ]);
      expect(result.exitCode, 2);
      expect(result.stderr, contains('--force'));
      expect(file.readAsStringSync(), original);
      expect(await cli.runCli(['--init', '--force', builder.path]), 0);
      expect(PreflightConfig.load(builder.path).failOn, Severity.error);
    });

    test('returns 0 on clean project and writes JSON report file', () async {
      builder.seedValidFlutterApp();
      final outPath = p.join(builder.path, 'build', 'report.json');

      final exitCode = await cli.runCli(<String>[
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

      final exitCode = await cli.runCli(<String>[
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

      final exitCode = await cli.runCli(<String>[
        '--format=json',
        '--fail-on=none',
        '--output=${p.join(builder.path, 'out.json')}',
        builder.path,
      ]);

      expect(exitCode, equals(0));
    });

    test('returns 2 when target directory does not exist', () async {
      final exitCode = await cli.runCli(<String>[
        p.join(builder.path, 'non_existent_dir'),
      ]);
      expect(exitCode, equals(2));
    });
  });
}
