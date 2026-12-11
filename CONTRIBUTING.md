# Contributing to `flutter_preflight`

Thank you for considering contributing to `flutter_preflight`! We welcome bug reports, documentation improvements, and new pre-flight rules.

## Local Setup

1. Ensure you have Dart SDK `>= 3.5.0` installed.
2. Clone the repository and install dependencies:

```bash
git clone https://github.com/azizomerr/flutter-preflight.git
cd flutter-preflight
dart pub get
```

3. Run formatting, static analysis, and all tests:

```bash
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
```

## How to Add a New `PreflightRule`

The easiest way to contribute is adding a focused pre-flight check:

1. Create a new class in `lib/src/rules/<your_rule>_rule.dart` extending `PreflightRule`.
2. Give it a unique kebab-case `id`, clear `name`, `description`, `category`, and `defaultSeverity`.
3. Implement `List<Finding> run(ProjectContext context)` without mutating files on disk and include actionable `hint` text.
4. Register an instance in `lib/src/rules/rule_registry.dart` and export it in `lib/flutter_preflight.dart`.
5. Add unit tests using `TestProjectBuilder` in `test/rules/`.
6. Document the new rule in `README.md`.

## Pull Request Checklist

- [ ] Code is formatted with `dart format .`
- [ ] `dart analyze --fatal-infos` passes with zero issues
- [ ] `dart test` passes and covers new behavior or bug fixes
- [ ] Sensitive strings in tests are constructed safely without real credentials
