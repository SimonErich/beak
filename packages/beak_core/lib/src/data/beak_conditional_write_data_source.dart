import '../query/beak_record.dart';

/// Optional data-source capability: writes that apply only while the record
/// still holds the revision a caller read.
///
/// A graph save carries, with each update and delete, the update timestamp
/// the form loaded (`BeakSaveOperation.expectedUpdatedAt`). A source with this
/// capability checks it and writes in one step, so two editors cannot
/// overwrite each other; the commit service refuses such an operation over a
/// source without it. `BeakCommitCapabilities.conditionalWrites` reports it.
abstract interface class BeakConditionalWriteDataSource {
  /// Applies [values] to record [id] of [table] only while its stored update
  /// timestamp equals [expectedUpdatedAt], and returns the stored record.
  ///
  /// A change stamps a new revision. Values that change nothing keep the
  /// stored timestamp, so other editors are not invalidated, yet the check
  /// still runs, so a concurrent change still refuses the write.
  ///
  /// Throws a `BeakConflictException` when the record changed or is gone, and
  /// a `BeakValidationException` when its model keeps no update timestamp.
  Future<BeakRecord> updateIfUnchanged(
    String table,
    Object id,
    BeakRecord values, {
    required DateTime expectedUpdatedAt,
  });

  /// Deletes record [id] of [table] (moving it to the trash when its model
  /// soft-deletes) only while its stored update timestamp equals
  /// [expectedUpdatedAt].
  ///
  /// Throws a `BeakConflictException` when the record changed or is gone, and
  /// a `BeakValidationException` when its model keeps no update timestamp.
  Future<void> deleteIfUnchanged(
    String table,
    Object id, {
    required DateTime expectedUpdatedAt,
  });
}
