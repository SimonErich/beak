import 'dart:convert';

import 'package:args/command_runner.dart';

import '../cli_environment.dart';
import '../introspect/beak_live_schema.dart';
import 'doctor/beak_check.dart';
import 'doctor/diagnose.dart';

export 'doctor/beak_check.dart';
export 'doctor/diagnose.dart' show diagnose;
export 'doctor/server_import_checks.dart' show serverImportChecks;

/// Diagnoses the Beak project it is run in.
///
/// Every check asks about the project under
/// [BeakCliEnvironment.rootDirectory], and nothing about the repository Beak
/// itself is developed in, so a healthy project passes with exit code 0. The
/// checks are composed by [diagnose]; each family lives in its own library
/// under `doctor/`. `--json` prints the same verdict as one JSON document on
/// [BeakCliEnvironment.out], and nothing else.
final class DoctorCommand extends Command<int> {
  /// Creates the command bound to [environment].
  ///
  /// [readSchema] is the seam the drift check reads the live schema through;
  /// tests pass their own so the check runs without a database.
  DoctorCommand(this.environment, {BeakLiveSchemaReader? readSchema})
    : _readSchema = readSchema ?? beakReadLiveSchema {
    argParser.addFlag(
      'json',
      help: 'Report as JSON, for CI.',
      negatable: false,
    );
  }

  /// The seams this command runs against.
  final BeakCliEnvironment environment;

  /// How the drift check reads the live schema.
  final BeakLiveSchemaReader _readSchema;

  @override
  String get name => 'doctor';

  @override
  String get description => 'Diagnose this Beak project.';

  @override
  Future<int> run() async {
    final List<BeakCheck> checks = await diagnose(
      environment,
      readSchema: _readSchema,
    );
    final bool healthy = checks.every(
      (check) => check.status != BeakCheckStatus.fail,
    );
    if (argResults?.flag('json') ?? false) {
      environment.out.writeln(
        const JsonEncoder.withIndent('  ').convert({
          'healthy': healthy,
          'checks': [for (final check in checks) check.toJson()],
        }),
      );
      return healthy ? 0 : 1;
    }
    for (final check in checks) {
      final String badge = switch (check.status) {
        BeakCheckStatus.ok => 'OK  ',
        BeakCheckStatus.warn => 'WARN',
        BeakCheckStatus.fail => 'FAIL',
      };
      environment.out.writeln('  $badge ${check.label}');
      if (check.remedy case final String remedy) {
        environment.out.writeln('       → $remedy');
      }
    }
    environment.out.writeln(
      healthy ? 'All checks passed.' : 'Some checks failed.',
    );
    return healthy ? 0 : 1;
  }
}
