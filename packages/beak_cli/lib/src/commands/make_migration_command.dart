import 'dart:io';

import 'package:args/command_runner.dart';

import '../cli_environment.dart';
import '../introspect/beak_live_schema.dart';
import '../introspect/beak_schema_introspection.dart';
import '../naming.dart';
import '../schema/beak_drift_migration_emitter.dart';
import '../schema/beak_migration_timestamp.dart';
import '../schema/beak_schema_drift.dart';
import '../schema/beak_schema_reader.dart';
import 'command_arguments.dart';
import 'prepare_command.dart';

/// The `beak make:migration Name` command — an empty, correctly-named
/// migration for a change `beak prepare` cannot derive.
///
/// `prepare` writes the create-table migration for any model whose table
/// nothing creates, so this is for everything else: adding a column to a
/// shipped table, backfilling data, dropping something. The scaffold gives
/// the timestamped name — worm runs migrations in that order — and leaves
/// the body to you.
///
/// ```console
/// $ beak make:migration AddStatusToProducts
///   created lib/migrations/add_status_to_products.dart
/// ```
final class MakeMigrationCommand extends Command<int> {
  /// Creates the command bound to [environment].
  ///
  /// [readSchema] is how `--from-drift` reads the live schema; tests pass
  /// their own so the command runs without a database.
  MakeMigrationCommand(this.environment, {BeakLiveSchemaReader? readSchema})
    : _readSchema = readSchema ?? beakReadLiveSchema {
    argParser
      ..addFlag(
        'from-drift',
        help:
            'Fill the migration in from the difference between the schema '
            'classes and the database.',
        negatable: false,
      )
      ..addFlag(
        'force',
        help: 'Replace the file if a migration of this name already exists.',
        negatable: false,
      );
  }

  /// The seams this command runs against.
  final BeakCliEnvironment environment;

  /// How `--from-drift` reads the live schema.
  final BeakLiveSchemaReader _readSchema;

  @override
  String get name => 'make:migration';

  @override
  String get description => 'Scaffold an empty, correctly-named migration.';

  @override
  String get invocation =>
      'beak make:migration <Name> [--from-drift] [--force]';

  @override
  Future<int> run() async {
    final String className = upperCamelArgument(
      argResults,
      what: 'migration',
      usage: usage,
    );
    final String snake = snakeCaseOf(className);
    final String stamp = beakMigrationTimestampOf(environment.now());
    // Before anything is written: a migration outside a Beak project has
    // nothing to run it.
    if (beakNotAProjectAt(environment.rootDirectory) case final String reason) {
      return environment.fail(reason);
    }
    final String path = 'lib/migrations/$snake.dart';
    if (environment.fileAt(path).existsSync() && !_force) {
      // A migration is the project's the moment it is written, and often
      // edited before it has run; scaffolding over it would lose that work.
      return environment.fail(
        '$path already exists',
        hint: 'pick another name, or pass --force to replace it',
      );
    }
    if (argResults?.flag('from-drift') ?? false) {
      return _writeFromDrift(className: className, snake: snake, stamp: stamp);
    }
    environment.writeFile('lib/migrations/$snake.dart', '''
import 'package:beak/migrations.dart';

/// ${sentenceCaseOf(snake)}.
final class $className extends Migration {
  /// Creates the migration.
  const $className();

  @override
  String get name => '${stamp}_$snake';

  @override
  Future<void> upSchema(Schema schema) async {
    // e.g. await schema.alter('products', (table) {
    //   table.string('status', length: 20).makeNullable();
    // });
  }

  @override
  Future<void> downSchema(Schema schema) async {
    // The inverse of upSchema, so a rollback is not a restore from backup.
  }
}
''');
    return 0;
  }

  /// Whether `--force` says to replace an existing migration.
  bool get _force => argResults?.flag('force') ?? false;

  /// Writes the migration the live database needs to match the models.
  ///
  /// The columns come from drift rather than from reading the migrations,
  /// because a Beak migration derives its columns from the model at runtime
  /// and never names them. Only a column a field declares is written: the
  /// rest of what drift reports needs a decision, not a column.
  Future<int> _writeFromDrift({
    required String className,
    required String snake,
    required String stamp,
  }) async {
    final Directory root = environment.rootDirectory;
    final (schemas, schemaIssues) = BeakSchemaReader(root).read();
    if (schemaIssues.isNotEmpty) {
      return environment.fail(
        'cannot read the schema classes',
        hint: [
          for (final issue in schemaIssues) '${issue.path}: ${issue.message}',
        ].join('\n  '),
      );
    }

    final Uri url =
        beakDatabaseUrlOf(
          root,
          processEnvironment: environment.processEnvironment,
        ) ??
        Uri.parse(defaultSqliteUrl);
    if (!beakCanReadSchema(url)) {
      // Checked before reading: handed to the Postgres reader, an in-memory
      // SQLite URL would surface as a socket error on port 0.
      return environment.fail(
        beakIsSqliteUrl(url)
            ? 'the database is in-memory SQLite, which belongs to the process '
                  'that opened it; there is no schema on disk to compare '
                  'against'
            : 'Beak can read Postgres and SQLite schemas; "${url.scheme}" is '
                  'not supported yet',
      );
    }
    if (beakSqliteFileOf(url) != null && !beakSqliteFileExists(url, root)) {
      // Opening a SQLite file creates it, so looking would leave an empty
      // database behind and then report that it lacks nothing.
      return environment.fail(
        'there is no database yet, so there is nothing to compare the schema '
        'classes against',
        hint: 'run `beak migrate` first',
      );
    }
    final List<IntrospectedTable> tables;
    try {
      tables = await _readSchema(beakResolvedDatabaseUrl(url, root));
    } on Object catch (error) {
      return environment.fail('could not read the database schema: $error');
    }

    final List<BeakDrift> drift = beakSchemaDrift(
      schemas: schemas,
      tables: tables,
    );
    final String? contents = BeakDriftMigrationEmitter.emit(
      className: className,
      timestamp: stamp,
      description: sentenceCaseOf(snake),
      drift: drift,
    );
    // Report what cannot be written before deciding there is nothing to do:
    // "no drift" and "drift no migration can express" are different answers,
    // and conflating them tells someone their schema is applied when it is
    // not.
    final refusals = BeakDriftMigrationEmitter.unaddable(
      drift,
      isSqlite: beakIsSqliteUrl(url),
    );
    for (final MapEntry(key: problem, value: why) in refusals.entries) {
      environment.err.writeln(
        '  ! ${problem.table}.${problem.columnKey}: $why',
      );
    }
    if (contents == null) {
      if (refusals.isNotEmpty) {
        return environment.fail(
          'nothing written: every missing column needs a decision first',
        );
      }
      environment.out.writeln(
        '  nothing to add: the database already has every column the schema '
        'classes declare',
      );
      return 0;
    }
    environment.writeFile('lib/migrations/$snake.dart', contents);
    environment.out.writeln('  run `beak migrate` to apply it');
    return 0;
  }
}
