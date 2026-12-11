# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- `web-pwa-manifest` rule: validates `web/manifest.json` (valid JSON, non-empty `name`, `short_name` and `icons`, the default Flutter template description, and that referenced icon files exist). 


## [0.1.0] - 2026-12-11

### Added
- Initial release of `flutter_preflight` Dart library, CLI (`flutter-preflight`), and composite GitHub Action (`action.yml`).
- Pluggable `PreflightRule` engine with `preflight.yaml` configuration and CLI overrides (`--ignore`, `--only`, `--fail-on`, `--max-asset-kb`).
- 7 built-in pre-flight checks:
  - `pubspec-version`
  - `ios-plist-permissions`
  - `ios-privacy-manifest`
  - `ios-deployment-target`
  - `android-release-checks`
  - `unused-large-assets`
  - `secret-leak`
- 4 output reporters: `console` (ANSI), `json`, `github` (workflow annotations + Markdown job summary), and `sarif` (SARIF v2.1.0).
- Comprehensive unit and CLI integration test suite.
