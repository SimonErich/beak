import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:obers_ui_autoforms/obers_ui_autoforms.dart';

import 'beak_form_controller.dart';
import 'beak_form_layout.dart';
import 'beak_input_presentation.dart';
import 'beak_upload_field.dart';

/// The editor family that renders a form input.
enum BeakInputEditor {
  /// A string-backed configurable attribute, rendered by `BeakAttributeInput`.
  attribute,

  /// Beak's value input: a presentation or choices the placement asks for, or
  /// a column a plain field cannot edit (semantic values, JSON, dates and
  /// times, foreign keys and three-state booleans).
  value,

  /// A money amount, rendered by `BeakCurrencyField`.
  currency,

  /// The `OiAf*` field [beakFormFieldFor] maps the column to.
  field,
}

/// Decides which editor renders [input] in a form over [model]. It is the one
/// place a placement and its column choose an editor family.
BeakInputEditor beakInputEditorFor(BeakInput<Object> input, BeakModel model) {
  if (input.attributeType != null || input.attributeDefinition != null) {
    return BeakInputEditor.attribute;
  }
  final column = input.field.column;
  if (input.presentation != BeakInputPresentation.automatic ||
      input.choices != null ||
      input.maxLines != null ||
      input.controlHeightInPixels != null ||
      input.multilineContentPadding != null ||
      column.semantic.kind != BeakSemanticKind.none ||
      model.relationships.whereType<BeakBelongsTo>().any(
        (relation) => relation.foreignKey == column.key,
      ) ||
      switch (column) {
        BeakJsonColumn() || BeakDateTimeColumn() => true,
        BeakBoolColumn(:final tristate) => tristate,
        _ => false,
      }) {
    return BeakInputEditor.value;
  }
  return input.currency ? BeakInputEditor.currency : BeakInputEditor.field;
}

/// The `OiAf*` field bound to [controller] for a column that
/// [beakInputEditorFor] assigns to [BeakInputEditor.field].
///
/// Image and file columns render the upload field wired to
/// [uploader]/[filePicker]. Returns `null` for the columns that never get a
/// plain field: [BeakCustomColumn]s, which render through the custom escape
/// hatch, and the JSON and date-time columns the value input edits.
Widget? beakFormFieldFor({
  required BeakFormController controller,
  required BeakColumn column,
  BeakUploadClient? uploader,
  BeakFilePicker? filePicker,
  String? label,
  String? description,
  bool enabled = true,
  bool? obscureText,
}) {
  Enum slot() => controller.slotOf(column);
  return switch (column) {
    BeakCustomColumn() || BeakJsonColumn() || BeakDateTimeColumn() => null,
    BeakStringColumn(:final placeholder, :final maxLength) => OiAfTextInput(
      field: slot(),
      label: label ?? column.label,
      enabled: enabled,
      placeholder: placeholder.isEmpty ? null : placeholder,
      maxLength: maxLength,
      obscureText: obscureText ?? false,
      hint: description,
    ),
    BeakTextColumn() => OiAfTextInput.multiline(
      field: slot(),
      label: label ?? column.label,
      enabled: enabled,
      hint: description,
    ),
    BeakIntColumn(:final min, :final max) => OiAfNumberInput(
      field: slot(),
      label: label ?? column.label,
      enabled: enabled,
      min: min?.toDouble(),
      max: max?.toDouble(),
      decimalPlaces: 0,
      hint: description,
    ),
    BeakDecimalColumn(:final precision) => OiAfNumberInput(
      field: slot(),
      label: label ?? column.label,
      enabled: enabled,
      decimalPlaces: precision,
      hint: description,
    ),
    BeakBoolColumn() => OiAfSwitch(
      field: slot(),
      label: label ?? column.label,
      enabled: enabled,
    ),
    final BeakEnumColumn<Enum> enumColumn => OiAfSelect<Enum, Enum>(
      field: slot(),
      label: label ?? column.label,
      enabled: enabled,
      hint: description,
      options: [
        for (final option in enumColumn.values)
          OiAfOption(value: option, label: enumColumn.labelFor(option)),
      ],
    ),
    BeakColorColumn() => OiAfColorInput(
      field: slot(),
      label: label ?? column.label,
      hint: description,
      enabled: enabled,
    ),
    BeakRichTextColumn() => OiAfRichEditor(
      field: slot(),
      label: label ?? column.label,
      enabled: enabled,
    ),
    BeakUploadColumn() => BeakUploadField(
      controller: controller,
      column: column,
      uploader: uploader,
      filePicker: filePicker,
      label: label,
      enabled: enabled,
    ),
  };
}
