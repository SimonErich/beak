import 'package:beak_core/beak_core.dart';

/// A typed filter control declared once per resource — the sealed family
/// fixes how each renders and which predicate it contributes, so the bar
/// switches exhaustively and no `Map<String, dynamic>` ever appears.
///
/// Each variant binds to a typed field of the model and produces a specific
/// control and predicate: [BeakSelectFilter] (enum equality),
/// [BeakBoolFilter] (on/off), [BeakTextFilter] (contains),
/// [BeakDateRangeFilter] (between dates), [BeakNumberRangeFilter] (between
/// numbers), [BeakSemanticRangeFilter] (between exact money, calendar dates,
/// times or durations), [BeakRelationSelectFilter] (a related record) and
/// [BeakChoiceFilter] (named, ready-made predicates). Build them from the
/// model's field
/// references and list them on a [BeakResource] to add the list page's filter
/// bar:
///
/// ```dart
/// BeakResource(
///   model: const ProductModel(),
///   icon: const BeakIconToken(OiIcons.package),
///   filters: [
///     ProductModel.status.selectFilter(label: 'Status'),
///     ProductModel.name.textFilter(label: 'Name'),
///   ],
/// );
/// ```
// --8<-- [start:BeakFilterDef]
sealed class BeakFilterDef {
  /// Creates a filter over [field] labelled [label].
  BeakFilterDef({
    required this.column,
    required this.field,
    this._label,
    this.advanced = false,
  });

  /// Creates a filter over the [scalar] field, constraining its own column.
  BeakFilterDef.scalar(
    BeakScalarField<Object> scalar, {
    this._label,
    this.advanced = false,
  }) : column = scalar.column,
       field = scalar;

  /// The column the filter constrains.
  final BeakColumn column;

  final String? _label;

  /// The control label: the one given, else the field's label in the panel's
  /// language, read when the filter is shown.
  String get label => _label ?? field.label;

  /// Keeps a less frequent filter in the expandable section of a stacked editor.
  final bool advanced;

  /// The typed field the filter addresses, including related paths.
  final BeakFieldRef<Object> field;

  /// Root-qualified identity used for predicates and independent filter state.
  String get key => field.qualifiedKey;
}
// --8<-- [end:BeakFilterDef]

/// One named, typed predicate in a multiple-choice filter.
final class BeakFilterChoice {
  /// Choices may describe a single value or a compound domain predicate.
  const BeakFilterChoice({
    required this.key,
    required this.label,
    required this.filter,
  });

  /// Stable UI identity.
  final String key;

  /// Human-readable label.
  final String label;

  /// Predicate OR-ed with the other selected choices.
  final BeakFilter filter;
}

/// Visual treatment for named predicates, independent of their query semantics.
enum BeakChoiceFilterPresentation {
  /// Accessible checkboxes, optionally arranged in columns.
  checkboxes,

  /// Compact toggle chips for short option labels.
  chips,

  /// A searchable multi-select with removable selected chips.
  combobox,

  /// One choice at a time, with an explicit unconstrained option.
  radio,

  /// One named predicate in a compact dropdown, including an unconstrained choice.
  select,
}

/// Multiple named predicates combined with OR; other filters still use AND.
final class BeakChoiceFilter extends BeakFilterDef {
  /// [field] identifies the filter without user-authored storage keys.
  BeakChoiceFilter({
    required BeakScalarField<Object> field,
    super.label,
    required this.options,
    this.presentation = BeakChoiceFilterPresentation.checkboxes,
    this.columns = 1,
    this.allLabel,
    this.showCounts = false,
    this.addItemLabel,
    this.showLabel = true,
    super.advanced,
  }) : assert(columns > 0),
       super.scalar(field);

  /// Available choices, including compound predicates when useful.
  final List<BeakFilterChoice> options;

  /// Reuses Obers checkbox, chip, combobox, or radio controls.
  final BeakChoiceFilterPresentation presentation;

  /// Maximum checkbox columns; narrow containers fall back to one column.
  final int columns;

  /// Label of the unconstrained option in the radio and select presentations.
  final String? allLabel;

  /// Shows authoritative option counts for the applied query population: in
  /// a column beside each checkbox, and appended to the label as `Label (12)`
  /// in the chips, radio, select and combobox presentations.
  final bool showCounts;

  /// Shows the group heading; a single self-labelled checkbox may omit it.
  final bool showLabel;

  /// Optional prompt below removable selected values in a combobox.
  final String? addItemLabel;
}

/// An equality filter over a [BeakEnumColumn], rendered as an `OiSelect`.
///
/// The filter's field must address a [BeakEnumColumn]; its options populate
/// the dropdown. Selecting a value constrains the field to it (`eq`);
/// clearing it removes the predicate.
final class BeakSelectFilter extends BeakFilterDef {
  /// Creates the select filter.
  BeakSelectFilter({
    required BeakScalarField<Object> field,
    super.label,
    super.advanced,
  }) : super.scalar(field);
}

/// A three-state boolean select: true, false, or every record when cleared.
final class BeakBoolFilter extends BeakFilterDef {
  /// Creates the boolean filter.
  BeakBoolFilter({
    required BeakScalarField<Object> field,
    super.label,
    super.advanced,
  }) : super.scalar(field);
}

/// A substring filter rendered as a text input.
///
/// A non-empty, trimmed value constrains the column with `contains`; an
/// empty value contributes no predicate.
final class BeakTextFilter extends BeakFilterDef {
  /// Creates the text filter.
  BeakTextFilter({
    required BeakScalarField<Object> field,
    super.label,
    super.advanced,
  }) : super.scalar(field);
}

/// A `between` filter over a date column, rendered as an
/// `OiDateRangePickerField`.
///
/// Picking a start/end range constrains the column to it; clearing the
/// field removes the predicate.
final class BeakDateRangeFilter extends BeakFilterDef {
  /// Creates the date-range filter.
  BeakDateRangeFilter({
    required BeakScalarField<Object> field,
    super.label,
    super.advanced,
  }) : super.scalar(field);
}

/// An inclusive numeric range; either endpoint can be left open.
final class BeakNumberRangeFilter extends BeakFilterDef {
  /// Creates a numeric range over a typed field, including related paths.
  BeakNumberRangeFilter({
    required BeakScalarField<Object> field,
    super.label,
    super.advanced,
    this.showMinimum = true,
    this.showMaximum = true,
    this.minimumLabel,
    this.maximumLabel,
    this.placeholder,
  }) : assert(showMinimum || showMaximum),
       super.scalar(field);

  /// Whether the lower bound is editable.
  final bool showMinimum;

  /// Whether the upper bound is editable.
  final bool showMaximum;

  /// Example shown when either bound is empty.
  final String? placeholder;

  /// Label of the lower-bound input, in place of the default `<label> ≥`.
  final String? minimumLabel;

  /// Label of the upper-bound input, in place of the default `<label> ≤`.
  final String? maximumLabel;
}

/// A searchable related-record filter using a typed to-one relationship.
final class BeakRelationSelectFilter extends BeakFilterDef {
  /// Derives target identity, labels and option searches from [relationField].
  BeakRelationSelectFilter({
    required this.relationField,
    String? label,
    this.options,
    super.advanced,
  }) : super(
         column: relationField.target.primaryKey,
         label: label ?? relationField.label,
         field: relationField,
       );

  /// Relationship whose selected target must match.
  final BeakToOneField relationField;

  /// Optional permanent constraint and includes for the option query.
  final BeakOptionQuery? options;
}

/// Text filters from generated string fields, including related paths.
extension BeakTextFieldFilters on BeakScalarField<String> {
  /// Matches a case-insensitive substring.
  BeakTextFilter textFilter({String? label, bool advanced = false}) =>
      BeakTextFilter(field: this, label: label, advanced: advanced);
}

/// Numeric range filters from generated numeric fields.
extension BeakNumberFieldFilters<T extends num> on BeakScalarField<T> {
  /// Constrains the value between independently optional endpoints.
  BeakNumberRangeFilter numberRangeFilter({
    String? label,
    bool advanced = false,
    bool showMinimum = true,
    bool showMaximum = true,
    String? minimumLabel,
    String? maximumLabel,
    String? placeholder,
  }) => BeakNumberRangeFilter(
    field: this,
    label: label,
    advanced: advanced,
    showMinimum: showMinimum,
    showMaximum: showMaximum,
    minimumLabel: minimumLabel,
    maximumLabel: maximumLabel,
    placeholder: placeholder,
  );
}

/// Three-state filters for generated boolean fields.
extension BeakBooleanFieldFilters on BeakScalarField<bool> {
  /// Offers yes, no, and clearing back to every record.
  BeakBoolFilter boolFilter({String? label, bool advanced = false}) =>
      BeakBoolFilter(field: this, label: label, advanced: advanced);
}

/// Enum filters from generated enum fields.
extension BeakEnumFieldFilters<T extends Enum> on BeakScalarField<T> {
  /// Offers the model enum's labels and serialized values.
  BeakSelectFilter selectFilter({String? label, bool advanced = false}) =>
      BeakSelectFilter(field: this, label: label, advanced: advanced);
}

/// Calendar ranges from generated date fields.
extension BeakDateFieldFilters on BeakScalarField<DateTime> {
  /// Includes the whole selected final calendar day.
  BeakDateRangeFilter dateRangeFilter({String? label, bool advanced = false}) =>
      BeakDateRangeFilter(field: this, label: label, advanced: advanced);
}

/// Calendar-date ranges preserve the date without timezone conversion.
extension BeakCalendarDateFieldFilters on BeakScalarField<BeakDate> {
  /// Includes both supplied calendar endpoints.
  BeakSemanticRangeFilter dateRangeFilter({
    String? label,
    bool advanced = false,
    bool inline = false,
    List<BeakRangePreset<BeakDate>> presets = const [],
  }) => rangeFilter(
    label: label,
    advanced: advanced,
    inline: inline,
    presets: presets,
  );
}

/// Searchable relationship filters from generated to-one fields.
extension BeakRelationFieldFilters on BeakToOneField {
  /// Filters by a selected related record without manually naming keys.
  BeakRelationSelectFilter relationFilter({
    String? label,
    BeakOptionQuery? options,
    bool advanced = false,
  }) => BeakRelationSelectFilter(
    relationField: this,
    label: label,
    options: options,
    advanced: advanced,
  );
}

/// Named endpoints in the field's semantic type, such as a calendar date or money.
final class BeakRangePreset<T extends Object> {
  /// Either endpoint may be omitted for an open range.
  const BeakRangePreset({required this.label, this.lower, this.upper});

  /// Visible preset label.
  final String label;

  /// Inclusive start of the range.
  final T? lower;

  /// Inclusive end of the range.
  final T? upper;
}

/// An inclusive range over exact money, calendar dates, time or durations.
final class BeakSemanticRangeFilter extends BeakFilterDef {
  /// Creates a range whose endpoints use the model's semantic codec.
  BeakSemanticRangeFilter({
    required BeakScalarField<Object> field,
    super.label,
    super.advanced,
    this.inline = false,
    this.presets = const [],
  }) : super.scalar(field);

  /// Places endpoints side by side when the available width permits.
  final bool inline;

  /// Optional named ranges, followed by an editable Custom choice.
  final List<BeakRangePreset<Object>> presets;
}

/// Semantic range filters over generated fields, including related paths.
extension BeakSemanticFieldFilters<T extends Object> on BeakScalarField<T> {
  /// Preserves exact storage units while editing human-readable endpoints.
  BeakSemanticRangeFilter rangeFilter({
    String? label,
    bool advanced = false,
    bool inline = false,
    List<BeakRangePreset<T>> presets = const [],
  }) => BeakSemanticRangeFilter(
    field: this,
    label: label,
    advanced: advanced,
    inline: inline,
    presets: presets,
  );
}
