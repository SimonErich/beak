import 'package:args/args.dart';
import 'package:args/command_runner.dart';

import '../cli_environment.dart';
import '../serverpod/generator.dart';

/// Generates the admin from the Serverpod models and the definition classes.
///
/// `beak generate --project apps/shop_admin` reads the `serverpod:` and
/// `generate:` sections of that project's `beak.yaml`, the models under the
/// server, the newest migration and every `@Resource` class of the
/// definitions package. It checks each declared field against Serverpod and
/// writes a part next to each class, the package's `lib/src/generated/` and,
/// with `generate.handlers`, the server handler base classes. A changed file
/// is rewritten, a generated file nothing produces any more is deleted, and a
/// file without the generated header in a generated folder stops the run
/// instead of being touched.
///
/// `--check` writes nothing and exits non-zero when the output is stale,
/// missing a file or holds an orphan, which is what CI runs.
final class GenerateCommand extends Command<int> {
  /// Creates the command against [environment].
  GenerateCommand(this.environment) {
    argParser
      ..addOption(
        'project',
        help: 'The panel package whose beak.yaml configures the run.',
        valueHelp: 'path',
      )
      ..addFlag(
        'check',
        help: 'Write nothing; fail when the generated files are stale.',
        negatable: false,
      );
  }

  /// The injected seams.
  final BeakCliEnvironment environment;

  @override
  String get name => 'generate';

  @override
  String get description =>
      'Generate the admin models and server handlers from a Serverpod '
      'server and the definition classes.';

  @override
  String get invocation => 'beak generate [--project <path>] [--check]';

  @override
  Future<int> run() async {
    final ArgResults args = argResults!;
    final bool check = args.flag('check');
    final BeakGenerateResult result = runServerpodGenerate(
      environment,
      project: args.option('project'),
      check: check,
    );
    for (final warning in result.warnings) {
      environment.err.writeln('warning: $warning');
    }
    if (!check) {
      environment.out.writeln(
        'beak generate: ${result.written.length} written, '
        '${result.unchanged.length} unchanged.',
      );
    }
    if (!result.isSuccess) {
      return environment.fail(
        check
            ? 'the generated files are out of date'
            : 'a generated folder holds files beak generate did not write',
        hint: [
          ...result.problems,
          if (check) 'run `beak generate` to bring them up to date',
        ].join('\n  '),
      );
    }
    if (check) {
      environment.out.writeln('beak generate: generated files are up to date.');
    }
    return 0;
  }
}
