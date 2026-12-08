import '../query/beak_record.dart';
import 'beak_column.dart';
import 'beak_semantic.dart';

/// Reads [column]'s value in [record] as a [T], the one decoding rule shared
/// by typed fields and object schemas.
///
/// A semantic with a codec decodes the value (a date, an exact decimal, a
/// typed list); a JSON column read as anything but a string parses its
/// document; any other column reads through its own typed reader. Money on
/// an integer column read as an `int` stays in minor units, so the semantic
/// does not widen it to a decimal. A value of another shape reads as `null`.
///
/// [incompatible] answers when [column] cannot hold a [T] at all.
T? readColumnValue<T extends Object>(
  BeakColumn column,
  BeakRecord record, {
  required T? Function() incompatible,
}) {
  if (column case final BeakIntColumn intColumn
      when intColumn.semantic.kind == BeakSemanticKind.money && T == int) {
    return switch (intColumn.readFrom(record)) {
      final T typed => typed,
      _ => null,
    };
  }
  if (column.semantic.hasCodec) {
    return switch (column.semantic.tryDecode(record[column.key])) {
      final T value => value,
      _ => null,
    };
  }
  if (column case final BeakJsonColumn json when T != String) {
    return switch (json.readDocument(record[column.key])) {
      final T value => value,
      _ => null,
    };
  }
  return switch (column) {
    final BeakTypedColumn<T> typed => typed.readFrom(record),
    _ => incompatible(),
  };
}
