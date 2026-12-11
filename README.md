# flutter_preflight

[![CI](https://github.com/azizomerr/flutter-preflight/actions/workflows/ci.yml/badge.svg)](https://github.com/azizomerr/flutter-preflight/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Pre-flight release verifier for **Flutter**, **iOS**, and **Android** projects. Catch App Store Connect and Google Play rejections, misconfigurations, oversized assets, and leaked secrets in seconds — locally via CLI or automatically in **GitHub Actions** (with inline PR annotations, Markdown summaries, and SARIF Code Scanning).

---

## Why `flutter_preflight`?

Mobile release pipelines frequently fail *after* a 20-minute Xcode/Gradle build because of small configuration mistakes:
- Adding a Flutter plugin like `camera`, `geolocator`, or `local_auth` without the matching `NS*UsageDescription` key in `ios/Runner/Info.plist`.
- Missing or malformed `ios/Runner/PrivacyInfo.xcprivacy` (Apple Privacy Manifest) entries.
- Drifting `IPHONEOS_DEPLOYMENT_TARGET` values between `ios/Podfile` and `project.pbxproj`.
- Leaving `android:debuggable="true"` or a `com.example.*` `applicationId` in Android release config.
- Shipping multi-megabyte unused assets or accidentally committing `.env` files / live API keys.

`flutter_preflight` runs static cross-checks across your Dart, iOS, and Android files before you build or submit.

---

## Built-in Rules

| Rule ID | Category | Default Severity | What it checks |
| --- | --- | --- | --- |
| `pubspec-version` | `pubspec` | `error` | Valid semver + `+build` number for mobile apps; flags local `path:` and unpinned `git:` dependencies |
| `ios-plist-permissions` | `ios` | `error` | Cross-checks `pubspec.yaml` packages against `Info.plist` `NS*UsageDescription` keys and flags empty/placeholder strings |
| `ios-privacy-manifest` | `ios` | `warning` | Checks `ios/Runner/PrivacyInfo.xcprivacy` existence, XML validity, and Required Reason API codes |
| `ios-deployment-target` | `ios` | `warning` | Ensures `ios/Podfile` and `project.pbxproj` agree on `IPHONEOS_DEPLOYMENT_TARGET` and meet minimum target |
| `android-release-checks` | `android` | `error` | Checks `AndroidManifest.xml` (`debuggable`, `usesCleartextTraffic`) and Gradle (`com.example.*`, `minSdk`) |
| `unused-large-assets` | `assets` | `warning` | Flags missing declared assets, files above `max_asset_size_kb` (default `1024` KiB), and unreferenced assets |
| `secret-leak` | `security` | `error` | Detects high-confidence leaked credentials (AWS, Stripe, Google/Firebase, GitHub, Slack, PEM private keys) and `.env` files |
| `web-pwa-manifest` | `web` | `warning` | Checks that `web/manifest.json` exists and is valid JSON, has non-empty `name`, `short_name` and `icons`, flags the default Flutter template description, and verifies referenced icon files exist under `web/` |

---

## Quick Start (CLI)

### Install globally from source or pub

```bash
dart pub global activate flutter_preflight
```

Or run directly from a cloned checkout:

```bash
dart run bin/flutter_preflight.dart /path/to/your_flutter_app
```

### Common CLI Usage

```bash
# Run all checks on the current Flutter project
flutter-preflight .

# Emit JSON report
flutter-preflight --format=json .

# Emit SARIF v2.1.0 for GitHub Code Scanning
flutter-preflight --format=sarif --output=preflight.sarif .

# Fail CI on warnings as well as errors
flutter-preflight --fail-on=warning .

# List all built-in rules
flutter-preflight --list-rules
```

### Exit Codes

| Code | Meaning |
| --- | --- |
| `0` | Passed (no findings at or above `--fail-on`) |
| `1` | One or more findings met or exceeded `--fail-on` |
| `2` | Invalid arguments, unreadable config, or missing project directory |

---

## GitHub Action Usage

Add `.github/workflows/preflight.yml` to any Flutter repository:

```yaml
name: Release Preflight

on:
  pull_request:
  push:
    branches: [main]

jobs:
  preflight:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: azizomerr/flutter-preflight@v0.1.0
        with:
          path: '.'
          format: 'github'
          fail-on: 'error'
          sarif-file: 'preflight.sarif'

      - name: Upload SARIF report
        if: always()
        uses: github/codeql-action/upload-sarif@v3
        with:
          sarif_file: preflight.sarif
```

---

## Configuration (`preflight.yaml`)

Create an optional `preflight.yaml` in your project root to customize thresholds, disable rules, or override severities:

```yaml
fail_on: error # error | warning | info
max_asset_size_kb: 1024
min_ios_deployment_target: "13.0"
min_android_sdk: 21
check_unused_assets: true

ignore_rules:
  - ios-privacy-manifest

rules:
  unused-large-assets: warning
  ios-deployment-target:
    severity: error
```

---

## Contributing

Contributions are very welcome — especially new `PreflightRule` implementations (for example, additional `pubspec` permission mappings, Android 15/16 Play Store checks, or macOS/web release checks)!

Please read [CONTRIBUTING.md](CONTRIBUTING.md) for the step-by-step guide to adding a rule and running tests locally.

---

## License

Licensed under the [MIT License](LICENSE).
