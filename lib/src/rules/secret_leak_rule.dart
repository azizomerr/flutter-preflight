import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/finding.dart';
import '../core/preflight_rule.dart';
import '../core/project_context.dart';
import '../core/severity.dart';

class _SecretSignature {
  const _SecretSignature({
    required this.name,
    required this.pattern,
  });

  final String name;
  final RegExp pattern;
}

/// Scans project source and config files for accidental hardcoded credentials.
class SecretLeakRule extends PreflightRule {
  /// Creates a [SecretLeakRule].
  const SecretLeakRule();

  static final List<_SecretSignature> _signatures = <_SecretSignature>[
    _SecretSignature(
      name: 'Private Key PEM block',
      pattern: RegExp(
        r'-----BEGIN (?:RSA |EC |DSA |OPENSSH )?PRIVATE KEY-----',
      ),
    ),
    _SecretSignature(
      name: 'AWS Access Key ID',
      pattern: RegExp(r'\bAKIA[0-9A-Z]{16}\b'),
    ),
    _SecretSignature(
      name: 'Stripe Live Secret Key',
      pattern: RegExp(r'\bsk_live_[0-9A-Za-z]{16,}\b'),
    ),
    _SecretSignature(
      name: 'Google / Firebase API Key',
      pattern: RegExp(r'\bAIza[0-9A-Za-z\-_]{35}\b'),
    ),
    _SecretSignature(
      name: 'GitHub Personal Access Token',
      pattern:
          RegExp(r'\b(?:ghp_[0-9A-Za-z]{36}|github_pat_[0-9A-Za-z_]{22,})\b'),
    ),
    _SecretSignature(
      name: 'Slack Token',
      pattern: RegExp(r'\bxox[baprs]-[0-9A-Za-z-]{10,}\b'),
    ),
  ];

  static const Set<String> _ignoredDirs = <String>{
    '.git',
    '.dart_tool',
    'build',
    'Pods',
    '.symlinks',
    'node_modules',
    '.gradle',
  };

  static const Set<String> _scannableExtensions = <String>{
    '.dart',
    '.yaml',
    '.yml',
    '.json',
    '.plist',
    '.xcconfig',
    '.gradle',
    '.kts',
    '.xml',
    '.swift',
    '.kt',
    '.properties',
  };

  static const Set<String> _envSafeNames = <String>{
    '.env.example',
    '.env.sample',
    '.env.template',
  };

  static final RegExp _placeholderHint = RegExp(
    r'(example|sample|dummy|placeholder|your[_-]?key|xxxx|0000)',
    caseSensitive: false,
  );

  @override
  String get id => 'secret-leak';

  @override
  String get name => 'Hardcoded Secrets & .env Check';

  @override
  String get description =>
      'Scans source and configuration files for high-confidence hardcoded '
      'API keys, private keys, and sensitive .env files.';

  @override
  String get category => 'security';

  @override
  Severity get defaultSeverity => Severity.error;

  @override
  List<Finding> run(ProjectContext context) {
    final findings = <Finding>[];
    if (!context.rootDir.existsSync()) {
      return findings;
    }

    _scanDirectory(context.rootDir, context, findings);
    return findings;
  }

  void _scanDirectory(
    Directory dir,
    ProjectContext context,
    List<Finding> findings,
  ) {
    for (final entity in dir.listSync(followLinks: false)) {
      final base = p.basename(entity.path);
      if (entity is Directory) {
        if (_ignoredDirs.contains(base)) continue;
        _scanDirectory(entity, context, findings);
        continue;
      }

      if (entity is! File) continue;

      if (base == '.env' ||
          (base.startsWith('.env.') && !_envSafeNames.contains(base))) {
        final rel = context.relativePosixPath(entity.path);
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.warning,
            title: 'Environment file "$base" present in project',
            message:
                'Found "$rel" on disk. Ensure it is listed in .gitignore and '
                'never bundled as a Flutter asset.',
            file: rel,
            hint: 'Add "$base" to .gitignore and keep only a template '
                '.env.example in source control.',
          ),
        );
      }

      final ext = p.extension(base).toLowerCase();
      if (!_scannableExtensions.contains(ext) && !base.startsWith('.env')) {
        continue;
      }

      // Skip unusually large generated files (> 512 KiB)
      if (entity.lengthSync() > 512 * 1024) continue;

      final String content;
      try {
        content = entity.readAsStringSync();
      } on FileSystemException {
        continue;
      } on FormatException {
        continue;
      }

      _scanFileContent(
        content: content,
        relPath: context.relativePosixPath(entity.path),
        findings: findings,
      );
    }
  }

  void _scanFileContent({
    required String content,
    required String relPath,
    required List<Finding> findings,
  }) {
    final lines = content.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final lineText = lines[i];
      if (_placeholderHint.hasMatch(lineText)) continue;

      for (final sig in _signatures) {
        final match = sig.pattern.firstMatch(lineText);
        if (match == null) continue;

        final matched = match.group(0)!;
        final redacted = _redact(matched);
        findings.add(
          Finding(
            ruleId: id,
            severity: Severity.error,
            title: 'Potential ${sig.name} detected',
            message:
                'Matched ${sig.name} ($redacted) in $relPath. Never commit '
                'live credentials or private keys.',
            file: relPath,
            line: i + 1,
            hint:
                'Move the credential to CI secrets or runtime configuration and '
                'rotate the exposed key if it was committed.',
          ),
        );
      }
    }
  }

  static String _redact(String secret) {
    if (secret.length <= 10) return '***REDACTED***';
    return '${secret.substring(0, 6)}...${secret.substring(secret.length - 4)}';
  }
}
