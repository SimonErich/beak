import 'package:beak_core/beak_core.dart';

import 'beak_batch_preview.dart';
import 'beak_batch_validation.dart';

/// Builds a bulk-edit review through the normal shared validation engine.
abstract final class BeakBulkEdit {
  /// Applies typed [changes] to every baseline and reports failures per row.
  static BeakBatchPreview preview({
    required BeakModel model,
    required Iterable<BeakRecord> records,
    required List<BeakFieldChange<Object>> changes,
  }) {
    final seen = <String>{};
    var patch = const BeakRecord(values: {});
    for (final change in changes) {
      if (change.field.model.table != model.table ||
          change.field.path.isNotEmpty ||
          !seen.add(change.field.key) ||
          change.field.key == model.primaryKey.key) {
        throw const BeakConfigurationException(
          'Bulk edits need unique, direct, non-identity fields.',
        );
      }
      patch = change.apply(patch);
    }
    if (changes.isEmpty) {
      throw const BeakConfigurationException('Choose a field to edit.');
    }
    final baselines = records.toList(growable: false);
    final identities = <Object>{};
    for (final record in baselines) {
      final id = model.primaryKeyOf(record);
      if (id == null || !identities.add(id)) {
        throw const BeakConfigurationException(
          'Bulk edits require a unique identity for every selected record.',
        );
      }
    }
    var number = 0;
    return BeakBatchPreview(
      model: model,
      rows: [
        for (final record in baselines)
          BeakBatchRow(
            number: ++number,
            values: patch,
            initial: record,
            errors: beakBatchRowErrors(model, patch, initial: record),
          ),
      ],
    );
  }
}
