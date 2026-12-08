import '../dart_string.dart';
import '../schema/beak_schema_ir.dart';
import 'definition_set.dart';
import 'generate_issue.dart';
import 'generate_settings.dart';
import 'spy_model.dart';

/// The column kind a stored Dart type (from the newest migration) maps to.
BeakColumnKind columnKindOfDartType(String dartType) {
  final type = dartType.replaceAll('?', '');
  return switch (type) {
    'int' || 'Duration' || 'BigInt' => BeakColumnKind.integer,
    'double' => BeakColumnKind.decimal,
    'bool' => BeakColumnKind.boolean,
    'DateTime' => BeakColumnKind.dateTime,
    'UuidValue' => BeakColumnKind.string,
    _ => BeakColumnKind.string,
  };
}

/// Whether [name] reads as a foreign key (`authorId`).
bool isForeignKeyName(String name) => name.endsWith('Id');

/// The field a model shows by default: its first text column that is neither
/// the key nor a foreign key, else its first column.
String displayFieldOf(List<BeakColumnIr> columns) {
  for (final column in columns) {
    if (column.kind == BeakColumnKind.string &&
        column.fieldName != 'id' &&
        !isForeignKeyName(column.fieldName)) {
      return column.fieldName;
    }
  }
  return columns.isEmpty ? 'id' : columns.first.fieldName;
}

/// The stored key of the column named [field] (by field name or key), or
/// [field] itself when no column has it.
String columnKeyFor(List<BeakColumnIr> columns, String field) {
  for (final column in columns) {
    if (column.fieldName == field || column.columnKey == field) {
      return column.columnKey;
    }
  }
  return field;
}

/// The Dart source of [field]'s default value: the one the definition class
/// reviewed, else Serverpod's own, or `null` when there is none.
String? defaultValueSource(
  SpyField field,
  DefinitionResource resource,
  ({BeakColumnKind kind, String? enumTypeName}) type,
) {
  final reviewed = resource.defaults[field.name];
  if (reviewed != null) return _literal(reviewed);
  final raw = field.defaultValue;
  if (raw == null || raw == 'now' || raw.isEmpty) return null;
  if (type.enumTypeName != null) return '${type.enumTypeName}.$raw';
  if (RegExp(r'^-?\d+(\.\d+)?$').hasMatch(raw) ||
      raw == 'true' ||
      raw == 'false' ||
      raw == 'null' ||
      raw.startsWith("'") ||
      raw.startsWith('"')) {
    return raw;
  }
  return dartString(raw);
}

String _literal(Object? value) => switch (value) {
  final String text => dartString(text),
  final bool boolean => '$boolean',
  final num number => '$number',
  null => 'null',
  _ => throw BeakGenerateException.single(
    'beak.yaml',
    'Unsupported default value "$value".',
  ),
};

/// Whether the column [name] holds money under the [money] convention.
bool isMoneyColumn(String name, BeakMoneyConvention? money) {
  if (money == null) return false;
  return money.fields.any((pattern) => _matches(pattern, name));
}

/// Whether the `DateTime` column [name] shows a date without a time.
bool isDateOnlyColumn(String name, BeakGenerateConventions conventions) =>
    conventions.dateOnly.any((pattern) => _matches(pattern, name));

/// Whether the column [name] appears on the detail view only: the primary
/// key ([isPrimaryKey]), the audit columns and the conventions' `detailOnly`
/// ones.
bool isDetailOnlyColumn(
  String name,
  BeakGenerateConventions conventions, {
  required bool isPrimaryKey,
}) =>
    isPrimaryKey ||
    const {'createdAt', 'updatedAt', 'deletedAt', 'isDeleted'}.contains(name) ||
    conventions.detailOnly.any((pattern) => _matches(pattern, name));

bool _matches(String pattern, String name) {
  if (!pattern.contains('*')) return pattern == name;
  final prefix = pattern.substring(0, pattern.indexOf('*'));
  final suffix = pattern.substring(pattern.indexOf('*') + 1);
  return name.startsWith(prefix) && name.endsWith(suffix);
}
