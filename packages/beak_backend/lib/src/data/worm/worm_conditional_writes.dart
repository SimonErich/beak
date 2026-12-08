import 'package:beak_core/beak_core.dart';
import 'package:worm/worm.dart';

import '../../common/beak_revision_timestamp.dart';
import 'beak_soft_delete.dart';

/// The version-guarded writes behind `WormDataSource`'s
/// [BeakConditionalWriteDataSource] capability.
///
/// Each write is one statement whose WHERE clause carries the exact stored
/// update timestamp, so a change that lands between the check and the write
/// makes it affect no row, and the write is refused as a conflict.
final class WormConditionalWrites {
  /// Writes through [adapter], reads a record through [getOne] and stamps new
  /// revisions and soft-delete markers with [now].
  const WormConditionalWrites({
    required this.adapter,
    required this.getOne,
    required this.now,
  });

  /// The connection the guarded statements run on.
  final DatabaseAdapter adapter;

  /// Reads one stored record of a table, or `null` when it is not there.
  final Future<BeakRecord?> Function(String table, Object id) getOne;

  /// The clock behind new revisions and soft-delete markers.
  final DateTime Function() now;

  /// Updates record [id] of [model] with [input] while its stored update
  /// timestamp matches [expected]; see
  /// [BeakConditionalWriteDataSource.updateIfUnchanged].
  Future<BeakRecord> update(
    BeakModel model,
    Object id,
    BeakRecord input,
    DateTime expected,
  ) async {
    final stored = await _requireRevision(model, id, expected);
    final current = await getOne(model.table, id);
    final unchanged = input.values.entries.every(
      (entry) => entry.value == current?[entry.key],
    );
    final values = unchanged
        ? <String, Object?>{}
        : ({...input.toRow()}..remove(model.primaryKey.key));
    // --8<-- [start:conditionalUpdate]
    // A no-op still checks the exact revision in SQL, so a concurrent change
    // rejects the graph. Retaining the stamp avoids invalidating other editors.
    values[model.updatedAtColumnKey] = unchanged
        ? stored
        : beakRevisionTimestamp(now(), previous: stored);
    final affected = await adapter.update(
      UpdateDescriptor(
        table: model.table,
        values: values,
        where: Field<Object>(
          model.primaryKey.key,
        ).eq(id).and(Field<DateTime>(model.updatedAtColumnKey).eq(stored)),
      ),
    );
    // --8<-- [end:conditionalUpdate]
    if (affected == 0) {
      if (unchanged && current != null) {
        // Changed-row engines can report zero for a matched no-op. Only an
        // explicit current/locking read may disambiguate it: a normal SELECT
        // could return an obsolete REPEATABLE READ snapshot after a race.
        if (adapter case final CurrentReadCapable currentReads) {
          var where = Field<Object>(
            model.primaryKey.key,
          ).eq(id).and(Field<DateTime>(model.updatedAtColumnKey).eq(stored));
          if (model.softDeletes) {
            where = where.and(beakSoftDeletePredicate(model));
          }
          final matched = await currentReads.selectOneCurrent(
            QueryDescriptor(table: model.table, where: where),
          );
          if (matched != null) return current;
        }
      }
      throw const BeakConflictException(
        'The record changed since it was loaded.',
      );
    }
    return await getOne(model.table, id) ??
        (throw const BeakInternalException(
          'The updated record could not be read.',
        ));
  }

  /// Deletes, or moves to the trash, record [id] of [model] while its stored
  /// update timestamp matches [expected]; see
  /// [BeakConditionalWriteDataSource.deleteIfUnchanged].
  Future<void> delete(BeakModel model, Object id, DateTime expected) async {
    final stored = await _requireRevision(model, id, expected);
    final where = Field<Object>(
      model.primaryKey.key,
    ).eq(id).and(Field<DateTime>(model.updatedAtColumnKey).eq(stored));
    final affected = model.softDeletes
        ? await adapter.update(
            UpdateDescriptor(
              table: model.table,
              values: beakSoftDeleteValues(model, now()),
              where: where.and(beakSoftDeletePredicate(model)),
            ),
          )
        : await adapter.delete(
            DeleteDescriptor(table: model.table, where: where),
          );
    if (affected == 0) {
      throw const BeakConflictException(
        'The record changed since it was loaded.',
      );
    }
  }

  /// The exact stored update timestamp of record [id], once it is known to
  /// match the [expected] one the caller read.
  Future<DateTime> _requireRevision(
    BeakModel model,
    Object id,
    DateTime expected,
  ) async {
    if (model.columnByKey(model.updatedAtColumnKey) is! BeakDateTimeColumn) {
      throw const BeakValidationException(
        'This model does not have an update timestamp.',
      );
    }
    // --8<-- [start:requireRevision]
    final current = await getOne(model.table, id);
    final stored = switch (current?[model.updatedAtColumnKey]) {
      BeakDateTimeValue(:final value) => value,
      _ => null,
    };
    if (stored == null || !beakRevisionMatches(expected, stored)) {
      throw const BeakConflictException(
        'The record changed since it was loaded.',
      );
    }
    return stored;
    // --8<-- [end:requireRevision]
  }
}
