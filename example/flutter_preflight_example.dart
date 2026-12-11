import 'dart:io';

import 'package:flutter_preflight/flutter_preflight.dart';

void main(List<String> args) {
  final target = args.isNotEmpty ? args.first : '.';
  const runner = PreflightRunner(rules: RuleRegistry.allRules);
  final report = runner.run(target);

  stdout.write(const ConsoleReporter().format(report));
}
