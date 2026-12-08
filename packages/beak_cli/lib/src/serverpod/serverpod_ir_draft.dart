import '../introspect/beak_schema_introspection.dart' show isSecretColumnName;
import '../schema/beak_schema_ir.dart';
import 'database_definition.dart';
import 'definition_checks.dart' show foreignKeyOf;
import 'definition_set.dart';
import 'generate_issue.dart';
import 'generate_settings.dart';
import 'serverpod_ir_columns.dart';
import 'serverpod_ir_kinds.dart';
import 'spy_model.dart';

/// A model on its way into the IR: its schema, before relations are added,
/// and the Serverpod facts the later steps read.
final class ServerpodModelDraft {
  /// Creates a draft of [schema] for the Serverpod class [spy].
  ServerpodModelDraft(
    this.schema,
    this.spy,
    this.db,
    this.resource,
    this.fields,
  );

  /// The schema so far; relations and shadow keys are added to it in place.
  final BeakSchemaIr schema;

  /// The Serverpod class.
  final SpyClass spy;

  /// Its table in the newest migration.
  final DbTable db;

  /// The definition class that admits it.
  final DefinitionResource resource;

  /// Its fields, inherited ones included, by name.
  final Map<String, SpyField> fields;

  /// The relation fields whose relations are still to be added.
  final List<String> relationFields = [];

  /// The fields the definition class hides.
  final List<String> hidden = [];
}

/// Drafts the Serverpod class [spy], stored as [db], the way [resource]
/// admits it: its exposed columns, display column, timestamps and soft
/// delete.
ServerpodModelDraft draftModel(
  SpyProject project,
  DbTable db,
  SpyClass spy,
  DefinitionResource resource,
  BeakGenerateSettings settings,
  BeakIssueSink issues,
) {
  final fields = {for (final field in project.fieldsOf(spy)) field.name: field};
  final columns = <BeakColumnIr>[];
  final relationFields = <String>[];
  final hidden = <String>[];
  final seen = <String>{};
  for (final field in fields.values) {
    final physical = field.columnName;
    if (resource.exclude.contains(field.name)) continue;
    if (resource.hidden.contains(field.name)) hidden.add(field.name);
    if (!field.persist) continue;
    if (field.isServerOnly) continue;
    if (isSecretColumnName(field.name) || isSecretColumnName(physical)) {
      continue;
    }
    final isRelation = field.relation != null;
    final scalarRelation = resource.scalarRelations.contains(field.name);
    if (isRelation && scalarRelation) {
      final fk = foreignKeyOf(field);
      if (db.columns.containsKey(fk) && seen.add(fk)) {
        columns.add(
          foreignKeyColumn(
            db.columns[fk]!,
            fk,
            resource,
            settings,
            hidden: false,
            formSlot: true,
          ),
        );
      }
      continue;
    }
    if (isRelation) {
      relationFields.add(field.name);
      final fk = field.relation!.field ?? foreignKeyOf(field);
      if (db.columns.containsKey(fk) && seen.add(fk)) {
        columns.add(
          foreignKeyColumn(
            db.columns[fk]!,
            fk,
            resource,
            settings,
            hidden: true,
            omitFromValues: false,
            formSlot: true,
          ),
        );
      }
      continue;
    }
    if (field.isCollection) {
      // A collection of another model is a relationship; only value lists
      // become a JSON column.
      if (project.classes.containsKey(field.elementType)) continue;
      columns.add(
        serverpodColumn(project, field, db, resource, settings, issues),
      );
      seen.add(field.name);
      continue;
    }
    columns.add(
      serverpodColumn(project, field, db, resource, settings, issues),
    );
    seen.add(field.name);
  }
  for (final field in relationFields) {
    final rel = fields[field]!.relation!;
    final fk = rel.field ?? foreignKeyOf(fields[field]!);
    if (db.columns.containsKey(fk) && seen.add(fk)) {
      columns.add(
        foreignKeyColumn(db.columns[fk]!, fk, resource, settings, hidden: true),
      );
    }
  }
  if (!seen.contains('id')) {
    if (db.columns['id'] case final DbColumn id) {
      columns.insert(
        0,
        foreignKeyColumn(id, 'id', resource, settings, hidden: false),
      );
    }
  }
  final display = resource.display ?? displayFieldOf(columns);
  final softDeletes =
      columns.any((column) => column.fieldName == 'deletedAt') &&
      columns.any((column) => column.fieldName == 'isDeleted');
  final timestamps =
      columns.any((column) => column.fieldName == 'createdAt') &&
      columns.any((column) => column.fieldName == 'updatedAt');
  final schema = BeakSchemaIr(
    className: spy.name,
    labelKey: resource.labelKey,
    table: spy.table!,
    libraryPath: resource.library,
    docComment: resource.docComment,
    columns: columns,
    relations: [],
    displayColumnKey: columnKeyFor(columns, display),
    displayTranslationRelation: resource.displayTranslation?.relationKey,
    displayTranslationColumn: resource.displayTranslation?.columnKey,
    displayTranslationLocale: resource.displayTranslation?.localeKey,
    softDeletes: softDeletes,
    timestamps: timestamps,
    managesSchema: false,
    hasBehavior: resource.hasBehavior,
    hasValidationRules: resource.hasValidationRules,
    hasPermissions: resource.hasPermissions,
    hasCapabilities: true,
    createdAtColumnKey: columnKeyFor(columns, 'createdAt'),
    updatedAtColumnKey: columnKeyFor(columns, 'updatedAt'),
    deletedAtColumnKey: columnKeyFor(columns, 'deletedAt'),
    isDeletedColumnKey: softDeletes ? columnKeyFor(columns, 'isDeleted') : null,
  );
  return ServerpodModelDraft(schema, spy, db, resource, fields)
    ..relationFields.addAll(relationFields)
    ..hidden.addAll(hidden);
}
