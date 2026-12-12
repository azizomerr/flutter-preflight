import 'dart:io';

import 'package:args/args.dart';
import 'package:flutter_preflight/flutter_preflight.dart';
import 'package:path/path.dart' as p;

const String _toolVersion = '0.1.0';

Future<void> main(List<String> arguments) async {
  exitCode = await runCli(arguments);
}

Future<int> runCli(List<String> arguments) async {
  final parser = _buildArgParser();

  final ArgResults results;
  try {
    results = parser.parse(arguments);
  } on FormatException catch (e) {
    stderr.writeln('Error: ${e.message}\n');
    _printUsage(parser);
    return 2;
  }

  if (results.flag('help')) {
    _printUsage(parser);
    return 0;
  }

  if (results.flag('version')) {
    stdout.writeln('flutter_preflight $_toolVersion');
    return 0;
  }

  if (results.flag('list-rules')) {
    _printRules();
    return 0;
  }

  final targetPath = results.rest.isNotEmpty ? results.rest.first : '.';
  if (!Directory(targetPath).existsSync()) {
    stderr.writeln('Error: Project directory "$targetPath" does not exist.');
    return 2;
  }

  if (results.flag('init')) {
    return _initConfig(targetPath, force: results.flag('force'));
  }
  if (results.flag('force')) {
    stderr.writeln('Error: --force requires --init.');
    return 2;
  }

  final configPath = results.option('config');
  final PreflightConfig baseConfig;
  try {
    baseConfig = PreflightConfig.load(targetPath, configPath: configPath);
  } on Object catch (e) {
    stderr.writeln('Error loading configuration: $e');
    return 2;
  }

  final ignoreList = _splitCsv(results.multiOption('ignore'));
  final onlyList = _splitCsv(results.multiOption('only'));

  final failOnOption = results.option('fail-on');
  Severity? failOnOverride;
  var neverFail = false;
  if (failOnOption != null) {
    if (failOnOption.trim().toLowerCase() == 'none') {
      neverFail = true;
    } else {
      try {
        failOnOverride = Severity.parse(failOnOption);
      } on FormatException catch (e) {
        stderr.writeln('Error: ${e.message}');
        return 2;
      }
    }
  }

  int? maxAssetKb;
  final maxAssetRaw = results.option('max-asset-kb');
  if (maxAssetRaw != null) {
    maxAssetKb = int.tryParse(maxAssetRaw);
    if (maxAssetKb == null || maxAssetKb <= 0) {
      stderr.writeln('Error: --max-asset-kb must be a positive integer.');
      return 2;
    }
  }

  final config = baseConfig.mergeWith(
    extraDisabledRules: ignoreList,
    onlyRulesOverride: onlyList,
    failOnOverride: failOnOverride,
    maxAssetSizeKbOverride: maxAssetKb,
  );

  const runner = PreflightRunner(rules: RuleRegistry.allRules);
  final report = runner.run(targetPath, config: config);

  final format = results.option('format') ?? 'console';
  final useColor = !results.flag('no-color') && stdout.hasTerminal;
  final Reporter reporter = switch (format) {
    'console' => ConsoleReporter(useColor: useColor),
    'json' => const JsonReporter(),
    'github' => const GithubReporter(),
    'sarif' => const SarifReporter(
        rules: RuleRegistry.allRules,
        toolVersion: _toolVersion,
      ),
    _ => throw StateError('Unsupported format: $format'),
  };

  final rendered = reporter.format(report);
  final outputPath = results.option('output');
  if (outputPath != null && outputPath.isNotEmpty) {
    File(outputPath)
      ..createSync(recursive: true)
      ..writeAsStringSync(rendered);
  } else {
    stdout.write(rendered);
  }

  if (results.flag('github-summary')) {
    final summaryFile = Platform.environment['GITHUB_STEP_SUMMARY'];
    if (summaryFile != null && summaryFile.isNotEmpty) {
      File(summaryFile).writeAsStringSync(
        '${GithubReporter.formatMarkdownSummary(report)}\n',
        mode: FileMode.append,
      );
    }
  }

  if (neverFail) return 0;
  return report.hasFailuresAtOrAbove(config.failOn) ? 1 : 0;
}

int _initConfig(String root, {required bool force}) {
  final file = File(p.join(root, 'preflight.yaml'));
  const defaults = PreflightConfig();
  try {
    if (!force) file.createSync(exclusive: true);
    file.writeAsStringSync(
        '''# Minimum severity that fails a check: error, warning or info.
fail_on: ${defaults.failOn.name}

# Warn about assets larger than this many KiB.
max_asset_size_kb: ${defaults.maxAssetSizeKb}
# Look for declared assets that are never referenced.
check_unused_assets: ${defaults.checkUnusedAssets}

# Minimum supported iOS version and Android API level.
min_ios_deployment_target: "${defaults.minIosDeploymentTarget}"
min_android_sdk: ${defaults.minAndroidSdk}
''');
  } on PathExistsException {
    stderr.writeln(
        'Error: ${file.path} already exists. Use --force to replace it.');
    return 2;
  } on FileSystemException catch (error) {
    stderr.writeln('Error writing ${file.path}: ${error.message}');
    return 2;
  }
  stdout.writeln('Wrote ${file.path}');
  return 0;
}

ArgParser _buildArgParser() {
  return ArgParser()
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Print this usage information.',
    )
    ..addFlag(
      'version',
      abbr: 'v',
      negatable: false,
      help: 'Print the tool version.',
    )
    ..addFlag(
      'init',
      negatable: false,
      help: 'Create preflight.yaml in the project directory and exit.',
    )
    ..addFlag(
      'force',
      negatable: false,
      help: 'Allow --init to replace an existing preflight.yaml.',
    )
    ..addFlag(
      'list-rules',
      negatable: false,
      help: 'List all built-in pre-flight rules and exit.',
    )
    ..addOption(
      'format',
      abbr: 'f',
      allowed: <String>['console', 'json', 'github', 'sarif'],
      defaultsTo: 'console',
      help: 'Output format (console, json, github, sarif).',
    )
    ..addOption(
      'fail-on',
      allowed: <String>['error', 'warning', 'info', 'none'],
      help: 'Minimum finding severity that triggers exit code 1.',
    )
    ..addOption(
      'config',
      abbr: 'c',
      help: 'Path to a preflight.yaml configuration file.',
    )
    ..addMultiOption(
      'ignore',
      help: 'Comma-separated rule IDs to disable.',
    )
    ..addMultiOption(
      'only',
      help: 'Comma-separated rule IDs to run exclusively.',
    )
    ..addOption(
      'max-asset-kb',
      help: 'Override maximum asset size threshold in KiB (default: 1024).',
    )
    ..addOption(
      'output',
      abbr: 'o',
      help: 'Write formatted report to a file instead of stdout.',
    )
    ..addFlag(
      'no-color',
      negatable: false,
      help: 'Disable ANSI colors in console output.',
    )
    ..addFlag(
      'github-summary',
      negatable: false,
      help: r'Append a Markdown table to $GITHUB_STEP_SUMMARY if set.',
    );
}

Set<String> _splitCsv(List<String> values) {
  final result = <String>{};
  for (final raw in values) {
    for (final part in raw.split(',')) {
      final trimmed = part.trim();
      if (trimmed.isNotEmpty) {
        result.add(trimmed);
      }
    }
  }
  return result;
}

void _printUsage(ArgParser parser) {
  stdout.writeln(
      'flutter_preflight $_toolVersion - Flutter/iOS/Android release verifier\n');
  stdout.writeln('Usage: flutter-preflight [options] [project_path]\n');
  stdout.writeln(parser.usage);
}

void _printRules() {
  stdout.writeln('Available built-in rules:\n');
  for (final rule in RuleRegistry.allRules) {
    stdout.writeln(
      '  ${rule.id.padRight(26)} [${rule.defaultSeverity.name.padRight(7)}] '
      '(${rule.category}) ${rule.description}',
    );
  }
}
