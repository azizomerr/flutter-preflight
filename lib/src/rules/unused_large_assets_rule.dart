import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/finding.dart';
import '../core/preflight_rule.dart';
import '../core/project_context.dart';
import '../core/severity.dart';

/// Flags missing declared assets, oversized asset files, and unreferenced files.
class UnusedLargeAssetsRule extends PreflightRule {
  /// Creates an [UnusedLargeAssetsRule].
  const UnusedLargeAssetsRule();

  @override
  String get id => 'unused-large-assets';

  @override
  String get name => 'Assets Size & Usage';

  @override
  String get description =>
      'Detects missing declared assets, oversized asset files exceeding the '
      'size threshold, and declared assets never referenced under lib/.';

  @override
  String get category => 'assets';

  @override
  Severity get defaultSeverity => Severity.warning;

  @override
  List<Finding> run(ProjectContext context) {
    final pubspec = context.pubspec;
    if (pubspec == null || pubspec.assets.isEmpty) {
      return const <Finding>[];
    }

    final findings = <Finding>[];
    final maxBytes = context.config.maxAssetSizeKb * 1024;
    final discoveredFiles = <File>[];

    for (final assetEntry in pubspec.assets) {
      final normalizedEntry = assetEntry.replaceAll('\\', '/');
      final isDirHint = normalizedEntry.endsWith('/');
      final trimmed = isDirHint
          ? normalizedEntry.substring(0, normalizedEntry.length - 1)
          : normalizedEntry;

      final dir = context.directory(trimmed);
      final file = context.file(trimmed);

      if (dir.existsSync()) {
        for (final entity in dir.listSync(recursive: false)) {
          if (entity is File) {
            discoveredFiles.add(entity);
          }
        }
      } else if (file.existsSync()) {
        discoveredFiles.add(file);
      } else {
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.warning,
            title: 'Declared asset path does not exist',
            message:
                'pubspec.yaml declares asset "$assetEntry", but it could not be '
                'found on disk.',
            file: 'pubspec.yaml',
            line: ProjectContext.findLine(pubspec.rawContent, assetEntry),
            hint:
                'Create the asset or remove the stale entry from pubspec.yaml.',
          ),
        );
      }
    }

    final libText = context.config.checkUnusedAssets
        ? _readAllDartUnderLib(context.directory('lib'))
        : null;

    final seenPaths = <String>{};
    for (final file in discoveredFiles) {
      final relPath = context.relativePosixPath(file.path);
      if (!seenPaths.add(relPath)) continue;

      final sizeBytes = file.lengthSync();
      if (sizeBytes > maxBytes) {
        final sizeKb = (sizeBytes / 1024).round();
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.warning,
            title: 'Oversized asset ($sizeKb KiB)',
            message: 'Asset "$relPath" is $sizeKb KiB, exceeding the '
                '${context.config.maxAssetSizeKb} KiB threshold.',
            file: relPath,
            hint:
                'Compress, resize, or convert "$relPath" to WebP/AVIF to keep '
                'app bundle sizes small.',
          ),
        );
      }

      if (libText != null && libText.isNotEmpty) {
        final baseName = p.posix.basename(relPath);
        if (!libText.contains(relPath) && !libText.contains(baseName)) {
          findings.add(
            Finding(
              ruleId: id,
              severity: Severity.info,
              title: 'Potentially unused asset',
              message:
                  'Asset "$relPath" is declared in pubspec.yaml but neither its '
                  'path nor filename was referenced in lib/.',
              file: relPath,
              hint:
                  'Remove unused assets or verify dynamic string interpolation '
                  'if loaded programmatically.',
            ),
          );
        }
      }
    }

    return findings;
  }

  static String _readAllDartUnderLib(Directory libDir) {
    if (!libDir.existsSync()) return '';
    final buffer = StringBuffer();
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        try {
          buffer.writeln(entity.readAsStringSync());
        } on FileSystemException {
          // Ignore unreadable files.
        }
      }
    }
    return buffer.toString();
  }
}
