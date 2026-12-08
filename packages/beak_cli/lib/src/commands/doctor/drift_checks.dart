import 'dart:io';

import '../../introspect/beak_live_schema.dart';
import '../../introspect/beak_schema_introspection.dart';
import '../../naming.dart';
import '../../schema/beak_drift_migration_emitter.dart';
import '../../schema/beak_schema_drift.dart';
import '../../schema/beak_schema_ir.dart';
import 'beak_check.dart';

/// How the live schema at [url] differs from [schemas], one check per
/// difference.
///
/// Warnings, never failures. Drift is a fact about a database rather than
/// about the project, and the fix is a migration someone has to write and
/// review — so `beak doctor` in CI should name it, not block on it.
/// [createdTables] are the tables a migration of the project creates, which
/// decide the remedy of a missing table.
Future<List<BeakCheck>> driftChecks(
  Uri url,
  BeakLiveSchemaReader readSchema,
  List<BeakSchemaIr> schemas,
  Directory root,
  Set<String> createdTables,
) async {
  final List<IntrospectedTable> tables;
  try {
    tables = await readSchema(beakResolvedDatabaseUrl(url, root));
  } catch (error) {
    // The database answered the probe but not the query, which is a
    // credentials or permissions problem rather than drift. Say which.
    return [
      BeakCheck(
        status: BeakCheckStatus.warn,
        label: 'could not read the database schema: $error',
        remedy: 'check the credentials in DATABASE_URL',
      ),
    ];
  }

  final List<BeakDrift> drift = beakSchemaDrift(
    schemas: schemas,
    tables: tables,
  );
  if (drift.isEmpty) {
    return const [
      BeakCheck(
        status: BeakCheckStatus.ok,
        label: 'the database matches the schema classes',
      ),
    ];
  }
  return [
    for (final problem in drift)
      BeakCheck(
        status: BeakCheckStatus.warn,
        label: problem.message,
        remedy: _remedyFor(
          problem,
          createdTables,
          isSqlite: beakIsSqliteUrl(url),
        ),
      ),
  ];
}

/// What to do about [problem], which depends on why the database differs.
///
/// A table that is missing while a migration creates it is a migration that
/// has not run yet, and `beak migrate` is the fix. A column missing from a
/// table that exists is drift: the create migration already ran without it,
/// and `--from-drift` writes the `alter`. Everything else is a decision no
/// command can make.
String _remedyFor(
  BeakDrift problem,
  Set<String> createdTables, {
  required bool isSqlite,
}) => switch (problem) {
  BeakMissingTable(:final table) =>
    createdTables.contains(table)
        ? 'beak migrate'
        : 'beak prepare, which writes the migration, then beak migrate',
  BeakMissingPivot(:final table, :final schema, :final relation) =>
    createdTables.contains(table) ||
            createdTables.contains(
              '${schema.relationsClass}.${relation.fieldName}',
            )
        ? 'beak migrate'
        : 'beak prepare, which writes the migration, then beak migrate',
  BeakMissingColumn(
    cause: BeakMissingColumnCause.declared || BeakMissingColumnCause.foreignKey,
    :final columnKey,
    :final table,
  ) =>
    _unaddableRemedy(problem, isSqlite: isSqlite) ??
        'beak make:migration Add${pascalCaseOf(columnKey)}To${pascalCaseOf(table)} '
            '--from-drift, then beak migrate',
  BeakMissingColumn() =>
    'beak make:migration <Name> and add the column yourself (--from-drift '
        'adds only the columns a field declares), then beak migrate',
  BeakUndeclaredColumn(:final schema) =>
    'declare the field on ${schema.className}, or drop the column with '
        'beak make:migration <Name>, then beak migrate',
};

/// The remedy for a column `--from-drift` would refuse, or `null` when it
/// would write the `alter`.
///
/// A unique column is already nullable, so it gets the advice
/// `make:migration --from-drift` prints for it: leave `unique: true` off,
/// backfill, then add the index in a migration of its own. A required column
/// is asked for a default or a nullable type.
String? _unaddableRemedy(BeakDrift problem, {required bool isSqlite}) {
  if (problem is! BeakMissingColumn) {
    return null;
  }
  final String? reason = BeakDriftMigrationEmitter.unaddable([
    problem,
  ], isSqlite: isSqlite)[problem];
  if (reason == null) {
    return null;
  }
  final String migrate =
      'beak make:migration Add${pascalCaseOf(problem.columnKey)}'
      'To${pascalCaseOf(problem.table)} --from-drift';
  return switch (problem.column) {
    BeakColumnIr(isUnique: true) =>
      '$reason; `$migrate` adds the column while it is not unique, then '
          'beak migrate',
    _ =>
      'give the field `@Column(defaultValue: ...)` or make it nullable, so '
          'that `$migrate` can add it, or write the migration yourself, then '
          'beak migrate',
  };
}
