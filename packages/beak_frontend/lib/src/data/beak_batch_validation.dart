import 'package:beak_core/beak_core.dart';
import 'package:meta/meta.dart';

/// The local validation failures of one batch row, keyed by field: the model's
/// edit rules, its defaults and derived values, then the shared
/// [BeakValidation], exactly as a form checks a record before saving.
///
/// [initial] is the stored record an update starts from; without it the row is
/// a create and missing fields take their defaults. A failure without a field
/// is reported under `_record`.
@internal
Map<String, List<String>> beakBatchRowErrors(
  BeakModel model,
  BeakRecord input, {
  BeakRecord? initial,
}) {
  try {
    model.behavior.validateEdits(input, initial: initial);
    final candidate = model.behavior.apply(
      const BeakValidation().applyDefaults(
        model,
        BeakRecord(
          values: {...?initial?.values, ...input.values},
          relations: {...?initial?.relations, ...input.relations},
        ),
        includeMissing: initial == null,
      ),
      initial: initial,
      overriddenFields: input.values.keys.toSet(),
    );
    return const BeakValidation().validate(
      model,
      candidate,
      isCreate: initial == null,
      initial: initial,
    );
  } on BeakValidationException catch (error) {
    return error.fieldErrors.isEmpty
        ? {
            '_record': [error.message],
          }
        : error.fieldErrors;
  }
}
