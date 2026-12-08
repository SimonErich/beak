import 'dart:io';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';

import 'cli_environment.dart';
import 'commands/agents_command.dart';
import 'commands/create_command.dart';
import 'commands/dev_command.dart';
import 'commands/docs_command.dart';
import 'commands/doctor_command.dart';
import 'commands/eject_command.dart';
import 'commands/generate_command.dart';
import 'commands/init_command.dart';
import 'commands/introspect_command.dart';
import 'commands/make_definition_command.dart';
import 'commands/make_migration_command.dart';
import 'commands/make_resource_command.dart';
import 'commands/migrate_command.dart';
import 'commands/prepare_command.dart';
import 'commands/seed_command.dart';
import 'project/beak_project_config.dart';
import 'serverpod/generate_issue.dart';
import 'version.dart';

/// Builds the `beak` [CommandRunner] with every command registered against
/// [environment]: `create`, `init`, `prepare`, `generate`, `dev`,
/// `introspect`, `eject`, `docs`, `agents`, `migrate`, `seed`,
/// `make:resource`, `make:definition`, `make:migration` and `doctor`.
///
/// The returned runner's `run` completes with the process exit code (or
/// `null` for `--help`); it throws [UsageException] on bad input, which the
/// `bin/beak.dart` entry point catches to exit `64`. A `beak.yaml` it cannot
/// read, a Serverpod definition `beak generate` refuses and a file it cannot
/// read or write end the command with one message on
/// [BeakCliEnvironment.err] instead of a stack trace.
///
/// ```dart
/// final runner = createBeakRunner(BeakCliEnvironment.production());
/// final int code = await runner.run([
///   'make:resource',
///   'Product',
///   '--fields',
///   'name:string,price:decimal',
/// ]) ?? 0;
/// ```
CommandRunner<int> createBeakRunner(BeakCliEnvironment environment) =>
    _BeakCommandRunner(environment)
      ..addCommand(CreateCommand(environment))
      ..addCommand(PrepareCommand(environment))
      ..addCommand(GenerateCommand(environment))
      ..addCommand(DevCommand(environment))
      ..addCommand(IntrospectCommand(environment))
      ..addCommand(
        InitCommand(
          environment,
          refreshAgentFiles: (env) async =>
              refreshAgentFiles(env, installSkills: true),
        ),
      )
      ..addCommand(DocsCommand(environment))
      ..addCommand(AgentsCommand(environment))
      ..addCommand(EjectCommand(environment))
      ..addCommand(MigrateCommand(environment))
      ..addCommand(SeedCommand(environment))
      ..addCommand(MakeResourceCommand(environment))
      ..addCommand(MakeDefinitionCommand(environment))
      ..addCommand(MakeMigrationCommand(environment))
      ..addCommand(DoctorCommand(environment));

/// The `beak` runner: the commands, plus the top-level `--version` flag.
final class _BeakCommandRunner extends CommandRunner<int> {
  _BeakCommandRunner(this.environment)
    : super('beak', 'Beak: scaffold, generate, and diagnose admin panels.') {
    argParser.addFlag(
      'version',
      help: 'Print the beak version and exit.',
      negatable: false,
    );
  }

  /// Where `--version` prints, and where a failure is reported.
  final BeakCliEnvironment environment;

  /// `EX_IOERR`: a file could not be read or written.
  static const int _ioErrorExitCode = 74;

  @override
  Future<int?> runCommand(ArgResults topLevelResults) async {
    if (topLevelResults.flag('version')) {
      environment.out.writeln('beak $beakCliVersion');
      return 0;
    }
    try {
      return await super.runCommand(topLevelResults);
    } on BeakProjectConfigException catch (exception) {
      // A `beak.yaml` the commands cannot read is the project's mistake, not
      // the tool's: say which key or line, rather than a stack trace.
      return environment.fail('$exception');
    } on BeakGenerateException catch (exception) {
      // A Serverpod model or definition class `beak generate` cannot use, met
      // by whichever command regenerated: every problem, one per line.
      return environment.fail(
        'beak generate cannot use the Serverpod project',
        hint: exception.issues.join('\n  '),
      );
    } on FileSystemException catch (exception) {
      // A folder that cannot be written to, or a file that cannot be read, is
      // the machine's answer, and `EX_IOERR` says so.
      final String? path = exception.path;
      environment.fail(
        '${exception.message}${path == null || path.isEmpty ? '' : ': $path'}'
        '${switch (exception.osError) {
          final OSError error => ' (${error.message})',
          null => '',
        }}',
      );
      return _ioErrorExitCode;
    }
  }
}
