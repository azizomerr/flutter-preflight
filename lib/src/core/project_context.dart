import 'dart:io';

import 'package:path/path.dart' as p;

import '../config/preflight_config.dart';
import '../parsers/pubspec_parser.dart';

/// Shared snapshot of a Flutter/Dart project inspected by pre-flight rules.
class ProjectContext {
  /// Creates a [ProjectContext] for [rootDir].
  ProjectContext({
    required this.rootDir,
    required this.config,
    this.pubspec,
    this.pubspecError,
  });

  /// Absolute root directory of the inspected project.
  final Directory rootDir;

  /// Effective configuration resolved from `preflight.yaml` and CLI flags.
  final PreflightConfig config;

  /// Parsed `pubspec.yaml`, or `null` if missing or invalid.
  final PubspecData? pubspec;

  /// Parse/read error for `pubspec.yaml`, if any.
  final String? pubspecError;

  /// Loads a [ProjectContext] from [rootPath] using [config].
  static ProjectContext load(String rootPath, PreflightConfig config) {
    final rootDir = Directory(p.normalize(p.absolute(rootPath)));
    final pubspecFile = File(p.join(rootDir.path, 'pubspec.yaml'));

    PubspecData? pubspec;
    String? pubspecError;

    if (pubspecFile.existsSync()) {
      try {
        pubspec = PubspecParser.parse(pubspecFile.readAsStringSync());
      } on Object catch (e) {
        pubspecError = e.toString();
      }
    }

    return ProjectContext(
      rootDir: rootDir,
      config: config,
      pubspec: pubspec,
      pubspecError: pubspecError,
    );
  }

  /// Resolves a [File] relative to [rootDir].
  File file(String relativePath) {
    return File(p.joinAll(<String>[rootDir.path, ...relativePath.split('/')]));
  }

  /// Resolves a [Directory] relative to [rootDir].
  Directory directory(String relativePath) {
    return Directory(
      p.joinAll(<String>[rootDir.path, ...relativePath.split('/')]),
    );
  }

  /// Converts an absolute [filePath] inside [rootDir] into a POSIX relative path.
  String relativePosixPath(String filePath) {
    final rel = p.relative(filePath, from: rootDir.path);
    return p.posix.joinAll(p.split(rel));
  }

  /// Finds the 1-based line number of the first line matching [pattern] in
  /// [content], or `null` if not found.
  static int? findLine(String content, Pattern pattern) {
    final lines = content.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (pattern.allMatches(lines[i]).isNotEmpty) {
        return i + 1;
      }
    }
    return null;
  }
}
