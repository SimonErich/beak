import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';

/// A column the database actually has, as reported by a schema reader.
///
/// Deliberately minimal: parity is about *presence*, and a richer shape would
/// make this assertion couple to one ORM's introspection API.
typedef BeakSchemaColumns = Map<String, Set<String>>;

/// Asserts that every model in [registry] has a table with the columns it
/// declares, and vice versa.
///
/// Nothing else asserts model ⟷ migration agreement. worm cannot: the
/// metadata to compare against is the [BeakModelRegistry], a Beak concept, so
/// the check lives here.
///
/// [actual] maps table name to the column names the schema has. Get it from
/// whatever your stack can introspect; the assertion does not care how.
///
/// ```dart
/// test('every model has its table', () async {
///   expectSchemaParity(
///     registry: buildRegistry(),
///     actual: await introspect(adapter),
///   );
/// });
/// ```
void expectSchemaParity({
  required BeakModelRegistry registry,
  required BeakSchemaColumns actual,
  Set<String> ignoreTables = const {},
  Set<String> ignoreColumns = const {},
}) {
  final problems = beakSchemaParityProblems(
    registry: registry,
    actual: actual,
    ignoreTables: ignoreTables,
    ignoreColumns: ignoreColumns,
  );
  if (problems.isNotEmpty) {
    fail(
      'Schema parity failed:\n${problems.map((line) => '  - $line').join('\n')}',
    );
  }
}

/// Every way [registry] and [actual] disagree, in reading order.
///
/// The pure half of [expectSchemaParity]: it returns the problems instead of
/// failing on them, so a tool that is not a test — `beak doctor` reporting
/// drift against a live database — can render them as its own diagnostics
/// rather than calling `fail` from `package:test`.
///
/// ```dart
/// for (final problem in beakSchemaParityProblems(
///   registry: buildBeakRegistry(),
///   actual: await adapter.introspectSchema(),
/// )) {
///   print(problem);
/// }
/// ```
List<String> beakSchemaParityProblems({
  required BeakModelRegistry registry,
  required BeakSchemaColumns actual,
  Set<String> ignoreTables = const {},
  Set<String> ignoreColumns = const {},
}) {
  final problems = <String>[];

  for (final model in registry.all) {
    if (ignoreTables.contains(model.table)) {
      continue;
    }
    final Set<String>? columns = actual[model.table];
    if (columns == null) {
      problems.add(
        'table "${model.table}" is missing — ${model.runtimeType} declares it '
        'but the schema has no such table',
      );
      continue;
    }
    for (final column in model.columns) {
      if (ignoreColumns.contains(column.key)) {
        continue;
      }
      if (!columns.contains(column.key)) {
        problems.add(
          '${model.table}.${column.key} is declared by the model but missing '
          'from the schema',
        );
      }
    }
    // A belongs-to's foreign key is a column the model implies rather than
    // declares, so check it separately.
    for (final relation in model.relationships) {
      if (relation is! BeakBelongsTo) {
        continue;
      }
      if (!columns.contains(relation.foreignKey)) {
        problems.add(
          '${model.table}.${relation.foreignKey} backs relationship '
          '"${relation.key}" but is missing from the schema',
        );
      }
    }
    if (model.softDeletes) {
      for (final key in [model.deletedAtColumnKey, ?model.isDeletedColumnKey]) {
        if (!columns.contains(key)) {
          problems.add(
            '${model.table} soft-deletes but the schema has no $key column',
          );
        }
      }
    }
  }
  return problems;
}

/// Asserts that every table in [actual] is claimed by a model in [registry].
///
/// The other direction of parity: a table nothing models is either dead
/// weight or a resource someone forgot to surface. Framework bookkeeping
/// tables are excluded by default.
void expectNoOrphanTables({
  required BeakModelRegistry registry,
  required BeakSchemaColumns actual,
  Set<String> ignoreTables = const {},
}) {
  final modelled = {for (final model in registry.all) model.table};
  final pivots = {
    for (final model in registry.all)
      for (final relation in model.relationships)
        if (relation is BeakBelongsToMany) relation.pivotTable,
  };
  final orphans = [
    for (final table in actual.keys)
      if (!modelled.contains(table) &&
          !pivots.contains(table) &&
          !ignoreTables.contains(table) &&
          !beakFrameworkTables.contains(table))
        table,
  ]..sort();

  if (orphans.isNotEmpty) {
    fail(
      'Tables with no model: ${orphans.join(', ')}.\n'
      'Add a model, or list them in ignoreTables if they are intentional.',
    );
  }
}

/// Bookkeeping tables migration frameworks create, never modelled by an app.
const Set<String> beakFrameworkTables = {
  'migrations',
  'worm_migrations',
  'schema_migrations',
  'ar_internal_metadata',
  'django_migrations',
  'flyway_schema_history',
  '_prisma_migrations',
};
