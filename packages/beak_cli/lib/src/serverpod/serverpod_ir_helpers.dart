import '../schema/beak_schema_ir.dart';
import 'generate_issue.dart';
import 'serverpod_ir_draft.dart';
import 'spy_model.dart';

/// Reports two drafts that map to one table, and every exposed column the
/// newest migration lacks.
void validateDefinitionSet(
  Map<String, ServerpodModelDraft> drafts,
  BeakIssueSink issues,
) {
  final tables = <String, String>{};
  for (final draft in drafts.values) {
    final table = draft.spy.table!;
    if (tables.containsKey(table)) {
      issues.add(
        draft.resource.path,
        '${draft.spy.name} and ${tables[table]} both map to "$table".',
      );
    }
    tables[table] = draft.spy.name;
    for (final column in draft.schema.columns) {
      if (!draft.db.columns.containsKey(column.columnKey)) {
        issues.add(
          draft.resource.path,
          '${draft.spy.name}.${column.fieldName} maps to '
          '"${column.columnKey}", which the newest migration lacks.',
        );
      }
    }
  }
}

/// The Serverpod enum [type] as the IR carries it.
BeakGeneratedEnum generatedEnumOf(SpyEnum type) => BeakGeneratedEnum(
  name: type.name,
  properties: {
    for (final entry in type.properties.entries) entry.key: entry.value,
  },
  values: [
    for (final value in type.values)
      BeakGeneratedEnumValue(value.name, value.properties),
  ],
);
