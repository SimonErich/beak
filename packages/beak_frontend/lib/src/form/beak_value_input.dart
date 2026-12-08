import 'package:beak_core/beak_core.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:obers_ui/obers_ui.dart';

import '../formatting/beak_formatting.dart';
import '../localization/beak_localizations.dart';
import 'beak_form_controller.dart';
import 'beak_input_codec.dart';
import 'beak_input_presentation.dart';

part 'value_input/boolean_input.dart';
part 'value_input/choice_inputs.dart';
part 'value_input/date_inputs.dart';
part 'value_input/number_input.dart';
part 'value_input/structured_inputs.dart';
part 'value_input/text_value_input.dart';
part 'value_input/value_group.dart';

/// Binds specialized semantic controls to the same automatic form controller.
class BeakBoundValueInput extends HookWidget {
  /// Creates a model-driven editor without a second source of form state.
  const BeakBoundValueInput({
    required this.controller,
    required this.column,
    this.label,
    this.description,
    this.enabled = true,
    this.error,
    this.presentation = BeakInputPresentation.automatic,
    this.choices,
    this.choiceMinWidthInPixels,
    this.choiceCardPadding,
    this.groupLabelAsField = false,
    this.controlWidthInPixels,
    this.allowCustom = false,
    this.maxLines,
    this.placeholder,
    this.showCounter,
    this.dateShortcuts = const [],
    super.key,
  });

  /// Controller owning the draft value.
  final BeakFormController controller;

  /// Storage and semantic metadata.
  final BeakColumn column;

  /// Optional placement label.
  final String? label;

  /// Optional placement guidance.
  final String? description;

  /// Whether edits are allowed.
  final bool enabled;

  /// Session or server validation feedback.
  final String? error;

  /// Optional control style.
  final BeakInputPresentation presentation;

  /// Current typed options, if constrained.
  final List<BeakInputOption<Object>>? choices;

  /// Minimum wrapping radio-card width; null keeps the vertical group.
  final double? choiceMinWidthInPixels;

  /// Optional padding for description-bearing choice cards.
  final EdgeInsetsGeometry? choiceCardPadding;

  /// Uses the input field label role instead of the radio section heading.
  final bool groupLabelAsField;

  /// Optional width of a quantity control.
  final double? controlWidthInPixels;

  /// Visible text lines, or the model default.
  final int? maxLines;

  /// Text prompt without replacing the label.
  final String? placeholder;

  /// Optional character counter visibility override.
  final bool? showCounter;

  /// Suggested dates without restricting the calendar.
  final List<BeakInputOption<BeakDate>> dateShortcuts;

  /// Whether tag suggestions are nonexclusive.
  final bool allowCustom;

  @override
  Widget build(BuildContext context) {
    useListenable(controller);
    return BeakValueInput(
      column: column,
      value: controller.valueOf<Object>(column),
      record: controller.buildData(),
      label: label,
      description: description,
      enabled: enabled,
      error: controller.inputErrors[column.key] ?? error,
      presentation: presentation,
      choices: choices,
      choiceMinWidthInPixels: choiceMinWidthInPixels,
      choiceCardPadding: choiceCardPadding,
      groupLabelAsField: groupLabelAsField,
      controlWidthInPixels: controlWidthInPixels,
      allowCustom: allowCustom,
      maxLines: maxLines,
      placeholder: placeholder,
      showCounter: showCounter,
      dateShortcuts: dateShortcuts,
      onChanged: (value) => controller.setValue<Object>(column, value),
      onError: (error) => controller.setInputError(column, error),
    );
  }
}

/// One reusable semantic editor, also used recursively for embedded objects.
///
/// The column's semantics and [presentation] pick one editor family; each
/// family is its own widget, so this class only dispatches.
class BeakValueInput extends StatelessWidget {
  /// Edits a typed value using metadata and reports incomplete text separately.
  const BeakValueInput({
    required this.column,
    required this.value,
    required this.onChanged,
    required this.onError,
    this.record = const BeakRecord(values: {}),
    this.label,
    this.description,
    this.enabled = true,
    this.error,
    this.presentation = BeakInputPresentation.automatic,
    this.choices,
    this.choiceMinWidthInPixels,
    this.choiceCardPadding,
    this.groupLabelAsField = false,
    this.controlWidthInPixels,
    this.allowCustom = false,
    this.maxLines,
    this.placeholder,
    this.showCounter,
    this.dateShortcuts = const [],
    super.key,
  });

  /// Storage and semantic metadata.
  final BeakColumn column;

  /// Current typed draft value.
  final Object? value;

  /// Owning record, used for per-record currency selection.
  final BeakRecord record;

  /// Receives successfully parsed values only.
  final ValueChanged<Object?> onChanged;

  /// Receives parser errors that must block submission.
  final ValueChanged<String?> onError;

  /// Optional placement label.
  final String? label;

  /// Optional guidance.
  final String? description;

  /// Whether editing is permitted.
  final bool enabled;

  /// Validation feedback from the enclosing form.
  final String? error;

  /// Optional control style.
  final BeakInputPresentation presentation;

  /// Current constrained choices.
  final List<BeakInputOption<Object>>? choices;

  /// Minimum wrapping radio-card width; null keeps the vertical group.
  final double? choiceMinWidthInPixels;

  /// Optional padding for description-bearing choice cards.
  final EdgeInsetsGeometry? choiceCardPadding;

  /// Uses the input field label role instead of the radio section heading.
  final bool groupLabelAsField;

  /// Optional width of a quantity control.
  final double? controlWidthInPixels;

  /// Visible text lines, or the model default.
  final int? maxLines;

  /// Text prompt without replacing the label.
  final String? placeholder;

  /// Optional character counter visibility override.
  final bool? showCounter;

  /// Suggested dates without restricting the calendar.
  final List<BeakInputOption<BeakDate>> dateShortcuts;

  /// Whether tags may fall outside the suggestions.
  final bool allowCustom;

  String get _title => label ?? column.label;

  /// Clears any parser error and reports [next] as the accepted value.
  void _commit(Object? next) {
    onError(null);
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final semantic = column.semantic;
    final kind = semantic.kind;
    final options =
        choices ??
        switch (column) {
          final BeakEnumColumn<Enum> enumeration => [
            for (final option in enumeration.values)
              BeakInputOption<Object>(option, enumeration.labelFor(option)),
          ],
          _ => null,
        };
    if (column case BeakBoolColumn(tristate: true)) {
      return _BooleanInput(input: this, tristate: true);
    }
    if (presentation == BeakInputPresentation.tags ||
        (kind == BeakSemanticKind.primitiveList &&
            semantic.listItemType == BeakPrimitiveType.string &&
            options == null &&
            presentation == BeakInputPresentation.automatic)) {
      return _TagsInput(input: this, options: options);
    }
    if (options != null) return _ChoiceInput(input: this, options: options);
    if (kind == BeakSemanticKind.calendarDate) {
      return _CalendarDateInput(input: this);
    }
    if ((kind, semantic.objectSchema) case (
      BeakSemanticKind.object,
      final BeakObjectSchema schema,
    ) when presentation != BeakInputPresentation.json) {
      return _ObjectInput(input: this, schema: schema);
    }
    if (kind == BeakSemanticKind.primitiveList &&
        presentation != BeakInputPresentation.json) {
      return _ListInput(input: this);
    }
    if (column is BeakDateTimeColumn) return _DateTimeInput(input: this);
    if (column is BeakBoolColumn) {
      return _BooleanInput(input: this, tristate: false);
    }
    if ((column is BeakIntColumn || column is BeakDecimalColumn) &&
        !semantic.hasCodec &&
        kind != BeakSemanticKind.percentage) {
      return _NumberInput(input: this);
    }
    return _TextValueInput(input: this);
  }
}
