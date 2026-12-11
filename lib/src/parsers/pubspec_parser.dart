import 'package:yaml/yaml.dart';

/// Parsed metadata extracted from a project's `pubspec.yaml`.
class PubspecData {
  /// Creates a [PubspecData].
  const PubspecData({
    required this.rawContent,
    required this.name,
    required this.version,
    required this.description,
    required this.publishTo,
    required this.dependencies,
    required this.devDependencies,
    required this.gitDependencies,
    required this.pathDependencies,
    required this.assets,
  });

  /// Raw text content of `pubspec.yaml`.
  final String rawContent;

  /// Package `name`, or `null` if omitted.
  final String? name;

  /// Package `version`, or `null` if omitted.
  final String? version;

  /// Package `description`, or `null` if omitted.
  final String? description;

  /// `publish_to` field, or `null` if omitted.
  final String? publishTo;

  /// Runtime dependency package names.
  final Set<String> dependencies;

  /// Dev dependency package names.
  final Set<String> devDependencies;

  /// Runtime dependencies declared with a `git:` source.
  final Set<String> gitDependencies;

  /// Runtime dependencies declared with a local `path:` source.
  final Set<String> pathDependencies;

  /// Declared entries under `flutter.assets`.
  final List<String> assets;
}

/// Parses `pubspec.yaml` into a [PubspecData] snapshot.
class PubspecParser {
  PubspecParser._();

  /// Parses [yamlContent] into [PubspecData].
  static PubspecData parse(String yamlContent) {
    final doc = loadYaml(yamlContent);
    if (doc is! YamlMap) {
      throw const FormatException('pubspec.yaml root must be a YAML mapping.');
    }

    final deps = <String>{};
    final gitDeps = <String>{};
    final pathDeps = <String>{};
    _extractDeps(
      doc['dependencies'],
      target: deps,
      gitDeps: gitDeps,
      pathDeps: pathDeps,
    );

    final devDeps = <String>{};
    _extractDeps(doc['dev_dependencies'], target: devDeps);

    final assets = <String>[];
    final flutterNode = doc['flutter'];
    if (flutterNode is YamlMap && flutterNode['assets'] is YamlList) {
      for (final entry in flutterNode['assets'] as YamlList) {
        if (entry != null) {
          final normalized = entry.toString().trim();
          if (normalized.isNotEmpty) {
            assets.add(normalized);
          }
        }
      }
    }

    return PubspecData(
      rawContent: yamlContent,
      name: doc['name']?.toString(),
      version: doc['version']?.toString(),
      description: doc['description']?.toString(),
      publishTo: doc['publish_to']?.toString(),
      dependencies: deps,
      devDependencies: devDeps,
      gitDependencies: gitDeps,
      pathDependencies: pathDeps,
      assets: assets,
    );
  }

  static void _extractDeps(
    Object? node, {
    required Set<String> target,
    Set<String>? gitDeps,
    Set<String>? pathDeps,
  }) {
    if (node is! YamlMap) return;
    for (final entry in node.entries) {
      final depName = entry.key.toString();
      target.add(depName);
      final spec = entry.value;
      if (spec is YamlMap) {
        if (spec.containsKey('git') && gitDeps != null) {
          gitDeps.add(depName);
        }
        if (spec.containsKey('path') && pathDeps != null) {
          pathDeps.add(depName);
        }
      }
    }
  }
}
