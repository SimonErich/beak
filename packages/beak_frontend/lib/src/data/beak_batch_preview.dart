import 'package:beak_core/beak_core.dart';

/// A typed change reusable across a selection of records.
final class BeakFieldChange<T extends Object> {
  /// Captures a field and a value checked against its Dart type.
  const BeakFieldChange(this.field, this.value);

  /// Target field, belonging directly to the edited model.
  final BeakScalarField<T> field;

  /// Proposed value, including an explicit null.
  final T? value;

  /// Applies this change without mutating the original record.
  BeakRecord apply(BeakRecord record) => field.writeTo(record, value);
}

/// One row in a reviewable import or bulk edit.
final class BeakBatchRow {
  /// Captures the proposed values, baseline and validation errors.
  BeakBatchRow({
    required this.number,
    required this.values,
    this.initial,
    Map<String, List<String>> errors = const {},
  }) : errors = Map.unmodifiable({
         for (final entry in errors.entries)
           entry.key: List<String>.unmodifiable(entry.value),
       });

  /// One-based source row number, including the CSV header when applicable.
  final int number;

  /// Submitted scalar values.
  final BeakRecord values;

  /// Existing record for an update, or null for a create.
  final BeakRecord? initial;

  /// Local validation failures keyed by field.
  final Map<String, List<String>> errors;

  /// Whether this row can be submitted for authoritative validation.
  bool get valid => errors.isEmpty;
}

/// An immutable preview; inspecting it never makes writes.
final class BeakBatchPreview {
  /// Captures rows for one model.
  BeakBatchPreview({required this.model, required Iterable<BeakBatchRow> rows})
    : rows = List.unmodifiable(rows);

  /// Shared metadata for every row.
  final BeakModel model;

  /// Rows and their field-level errors in source order.
  final List<BeakBatchRow> rows;

  /// Whether every row passed local validation and there is work to submit.
  bool get valid => rows.isNotEmpty && rows.every((row) => row.valid);

  /// Freezes independent graph saves with stable per-row recovery identities.
  List<BeakSavePlan> plans(String batchId) {
    if (!valid || batchId.isEmpty || batchId.length > 150) {
      throw const BeakValidationException(
        'Correct the batch preview before saving.',
      );
    }
    return List.unmodifiable([
      for (final row in rows) _plan(row, '$batchId-${row.number}'),
    ]);
  }

  BeakSavePlan _plan(BeakBatchRow row, String saveId) {
    final initial = row.initial;
    final id = initial == null ? null : model.primaryKeyOf(initial);
    if (initial != null && id == null) {
      throw const BeakConfigurationException(
        'Bulk updates require record identities.',
      );
    }
    final target = id == null
        ? BeakRecordRef.draft(model.table, 'row-${row.number}')
        : BeakRecordRef.existing(model.table, id);
    return BeakSavePlan(
      saveId: saveId,
      root: target,
      operations: [
        BeakSaveOperation(
          id: 'row',
          target: target,
          kind: id == null
              ? BeakSaveOperationKind.create
              : BeakSaveOperationKind.update,
          values: row.values,
          expectedUpdatedAt: switch (initial?[model.updatedAtColumnKey]?.raw) {
            final DateTime timestamp => timestamp,
            _ => null,
          },
        ),
      ],
    );
  }
}
