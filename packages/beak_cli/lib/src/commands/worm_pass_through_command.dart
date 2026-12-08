import 'package:args/command_runner.dart';

import '../cli_environment.dart';
import '../project/beak_dotenv.dart';
import 'prepare_command.dart';

/// A command that hands the rest of its arguments to the project's worm CLI.
///
/// The flags it declares are forwarded by name, and everything after a `--`
/// goes through untouched, so a flag worm has and Beak has not heard of is
/// one `--` away rather than out of reach.
abstract base class WormPassThroughCommand extends Command<int> {
  /// Creates the command against [environment].
  WormPassThroughCommand(this.environment);

  /// The injected seams.
  final BeakCliEnvironment environment;

  /// The names of the options forwarded as `--name=value`, when given.
  List<String> get forwardedOptions;

  /// The names of the flags forwarded as `--name`, when set.
  List<String> get forwardedFlags;

  /// The positional words, before any `--`.
  List<String> get words {
    final List<String> rest = argResults?.rest ?? const [];
    return rest.sublist(0, rest.length - passedThrough.length);
  }

  /// The arguments after `--`, which are not Beak's to interpret.
  List<String> get passedThrough {
    final List<String> arguments = argResults?.arguments ?? const [];
    final int separator = arguments.indexOf('--');
    return separator < 0 ? const [] : arguments.sublist(separator + 1);
  }

  /// The `WORM_ENV` the server would resolve: the shell over the project's
  /// `.env`, trimmed and lower-cased, or `null` when neither sets it.
  String? get resolvedWormEnv {
    final String? raw = BeakDotenv.resolve(
      environment.rootDirectory,
      processEnvironment: environment.processEnvironment,
    )['WORM_ENV']?.trim().toLowerCase();
    return raw == null || raw.isEmpty ? null : raw;
  }

  /// Runs worm's [subcommand] with the declared flags, any [implied]
  /// options, and the pass-through.
  Future<int> runWorm(String subcommand, {List<String> implied = const []}) =>
      runProjectCli(environment, [
        subcommand,
        for (final option in forwardedOptions)
          if (argResults?[option] case final String value) '--$option=$value',
        ...implied,
        for (final flag in forwardedFlags)
          if (argResults?[flag] == true) '--$flag',
        ...passedThrough,
      ]);
}

/// Regenerates, then runs the project's `bin/migrate.dart` with [args] in the
/// terminal, returning its exit code.
///
/// Preparing first is what makes a newly added migration or seeder take effect
/// without a separate command — the generated host lists them.
Future<int> runProjectCli(
  BeakCliEnvironment environment,
  List<String> args,
) async {
  final BeakPrepareResult prepared = runPrepare(environment);
  if (!prepared.isSuccess) {
    return prepared.exitCode;
  }
  return environment.runInteractive('dart', [
    'run',
    'bin/migrate.dart',
    ...args,
  ], workingDirectory: environment.rootDirectory.path);
}
