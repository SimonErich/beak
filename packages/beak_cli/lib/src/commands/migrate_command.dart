import 'package:args/command_runner.dart';

import 'worm_pass_through_command.dart';

/// What `beak migrate` can be asked to do, named the way a person says it.
///
/// Each maps to the subcommand of worm's CLI that does it, because
/// `bin/migrate.dart` is that CLI and knows nothing of these words.
enum BeakMigrateVerb {
  // --8<-- [start:BeakMigrateVerb]
  /// Apply the pending migrations, or the next `--steps` of them.
  up('migrate'),

  /// List which migrations are applied and which are pending.
  status('migrate:status'),

  /// Roll back the latest batch, or `--steps` of them.
  down('migrate:rollback'),

  /// Drop the tables and apply every migration again.
  fresh('migrate:fresh'),

  /// Roll every migration back, then apply them again.
  refresh('migrate:refresh');

  // --8<-- [end:BeakMigrateVerb]

  const BeakMigrateVerb(this.wormCommand);

  /// The worm subcommand this runs.
  final String wormCommand;

  /// Whether this verb drops or rewrites tables, and so needs `--force` in
  /// production.
  bool get isDestructive => this == fresh || this == refresh;

  /// The flags and options this verb takes, by name.
  ///
  /// Worm refuses a flag its subcommand does not know, with its own usage and
  /// exit `2`, so Beak refuses it first, as the usage error it is. `--steps`
  /// counts migrations for [up] and batches for [down]; `--step` is the
  /// spelling worm's own `migrate` uses, kept for [up].
  Set<String> get flags => switch (this) {
    up => const {'pretend', 'steps', 'step'},
    status => const {},
    down => const {'steps'},
    fresh => const {'seed', 'force'},
    refresh => const {'force'},
  };

  /// The option worm's subcommand reads the `--steps` count from: `--step`
  /// for `migrate`, `--steps` for `migrate:rollback`.
  String get wormStepsOption => this == up ? 'step' : 'steps';

  /// Every verb, spelled as typed and separated by [separator].
  static String spellings(String separator) =>
      values.map((verb) => verb.name).join(separator);

  /// The verb spelled [word], or `null` when there is none.
  static BeakMigrateVerb? parse(String word) {
    for (final verb in values) {
      if (verb.name == word) {
        return verb;
      }
    }
    return null;
  }
}

/// Runs the project's migrations, after regenerating the wiring.
///
/// A thin pass-through to the project's generated `bin/migrate.dart`, which
/// runs the worm CLI over the same host the server uses, so the schema and the
/// API can never come from different registries. Its output is the terminal's
/// and its exit code is this command's.
///
/// ```console
/// $ beak migrate status
/// $ beak migrate down --steps 2
/// $ beak migrate fresh --seed
/// $ beak migrate --pretend
/// ```
final class MigrateCommand extends WormPassThroughCommand {
  /// Creates the command against [environment].
  MigrateCommand(super.environment) {
    argParser
      ..addFlag(
        'pretend',
        help: 'Print the SQL without running it (up).',
        negatable: false,
      )
      ..addFlag(
        'seed',
        help: 'Run the seeders afterwards (fresh).',
        negatable: false,
      )
      ..addFlag(
        'force',
        help: 'Allow it when WORM_ENV=production (fresh, refresh).',
        negatable: false,
      )
      ..addOption(
        'steps',
        help:
            'Apply at most this many migrations (up), or roll back this many '
            'batches (down).',
        valueHelp: 'N',
      )
      ..addOption(
        'step',
        help: 'Same as --steps (up).',
        valueHelp: 'N',
        hide: true,
      );
  }

  @override
  String get name => 'migrate';

  @override
  String get description => 'Apply, inspect or roll back migrations.';

  @override
  String get invocation =>
      'beak migrate [${BeakMigrateVerb.spellings('|')}] [--pretend] '
      '[--steps N] [--seed] [--force] [-- <worm args>]';

  /// `--steps` reaches worm under the option name its subcommand reads, so it
  /// is forwarded by [run] rather than by name.
  @override
  List<String> get forwardedOptions => const [];

  @override
  List<String> get forwardedFlags => const ['pretend', 'seed', 'force'];

  /// The verbs a flag or option belongs to, for the message that says so.
  static String _homesOf(String name) => BeakMigrateVerb.values
      .where((verb) => verb.flags.contains(name))
      .map((verb) => '`beak migrate ${verb.name}`')
      .join(' or ');

  /// Throws when a flag was passed that [verb] does not take.
  void _requireFlagsOf(BeakMigrateVerb verb) {
    for (final name in ['pretend', 'step', 'steps', 'seed', 'force']) {
      if (!(argResults?.wasParsed(name) ?? false) ||
          verb.flags.contains(name)) {
        continue;
      }
      // `--step` is an alias, so the list names the flag the help shows.
      final List<String> shown = [
        for (final flag in verb.flags)
          if (flag != 'step') flag,
      ]..sort();
      final String takes = shown.isEmpty
          ? 'takes no flags'
          : 'takes ${shown.map((flag) => '--$flag').join(', ')}';
      throw UsageException(
        '--$name applies to ${_homesOf(name)}, not `beak migrate '
        '${verb.name}`, which $takes.',
        usage,
      );
    }
  }

  @override
  Future<int> run() {
    final List<String> spoken = words;
    if (spoken.length > 1) {
      throw UsageException(
        'Expected at most one of ${BeakMigrateVerb.spellings(', ')}.',
        usage,
      );
    }
    final BeakMigrateVerb? verb = spoken.isEmpty
        ? BeakMigrateVerb.up
        : BeakMigrateVerb.parse(spoken.single);
    if (verb == null) {
      throw UsageException(
        '"${spoken.single}" is not a migrate action; use one of '
        '${BeakMigrateVerb.spellings(', ')}.',
        usage,
      );
    }
    _requireFlagsOf(verb);
    if (verb.isDestructive &&
        !(argResults?.flag('force') ?? false) &&
        _isProduction()) {
      return Future.value(
        environment.fail(
          'refusing to run destructive command in production without --force',
        ),
      );
    }
    final String? steps = _steps();
    return runWorm(
      verb.wormCommand,
      implied: [if (steps != null) '--${verb.wormStepsOption}=$steps'],
    );
  }

  /// The `--steps` count, given as `--steps` or as its `--step` alias.
  String? _steps() {
    final String? steps = argResults?.option('steps');
    final String? step = argResults?.option('step');
    if (steps != null && step != null) {
      throw UsageException(
        '--step is another spelling of --steps; pass one of them.',
        usage,
      );
    }
    return steps ?? step;
  }

  /// Whether `WORM_ENV` names production, as the server would resolve it.
  ///
  /// Worm's own gate reads the process environment alone, so a `.env` that
  /// says `WORM_ENV=production` armed nothing. The same message and exit code,
  /// decided here from the environment the server resolves.
  bool _isProduction() => resolvedWormEnv == 'production';
}
