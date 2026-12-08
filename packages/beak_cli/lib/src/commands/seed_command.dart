import 'package:args/command_runner.dart';

import 'worm_pass_through_command.dart';

/// Runs the project's seeders, after regenerating the wiring.
///
/// ```console
/// $ beak seed
/// $ beak seed --class UserSeeder
/// ```
final class SeedCommand extends WormPassThroughCommand {
  /// Creates the command against [environment].
  SeedCommand(super.environment) {
    argParser
      ..addOption(
        'class',
        help: 'Run only the seeder with this name.',
        valueHelp: 'SeederName',
      )
      ..addOption(
        'env',
        help:
            'Filter the seeders by this environment instead of the active one.',
        valueHelp: 'name',
      )
      ..addFlag(
        'force',
        help: 'Ignore the environment filter and run every seeder.',
        negatable: false,
      );
  }

  @override
  String get name => 'seed';

  @override
  String get description => 'Run the project seeders.';

  @override
  String get invocation =>
      'beak seed [--class <SeederName>] [--env <name>] [--force] '
      '[-- <worm args>]';

  @override
  List<String> get forwardedOptions => const ['class', 'env'];

  @override
  List<String> get forwardedFlags => const ['force'];

  @override
  Future<int> run() {
    if (words.isNotEmpty) {
      throw UsageException(
        'beak seed takes no arguments; use --class to run one seeder.',
        usage,
      );
    }
    // Worm reads WORM_ENV from the process alone, so a `.env` value would
    // filter nothing. `--env` is worm's own way to name the environment, so
    // the resolved one goes through it unless the caller chose another.
    final String? active = resolvedWormEnv;
    return runWorm(
      'db:seed',
      implied: [
        if (argResults?['env'] == null && active != null) '--env=$active',
      ],
    );
  }
}
