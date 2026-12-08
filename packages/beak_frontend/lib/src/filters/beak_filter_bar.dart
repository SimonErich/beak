import 'dart:math' as math;

import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:obers_ui/obers_ui.dart';

import '../data/beak_data_changes.dart';
import '../di/beak_locator.dart';
import '../formatting/beak_field_format.dart';
import '../formatting/beak_formatting.dart';
import '../localization/beak_localizations.dart';
import '../state/use_beak_read.dart';
import 'beak_filter_def.dart';
import 'beak_filter_reads.dart';
import 'beak_filter_summary.dart';
import 'beak_semantic_range_control.dart';

part 'beak_filter_controls.dart';

/// Default arrangement for a filter bar.
enum BeakFilterBarPresentation {
  /// Compact filter chips that reveal their editor when opened.
  chips,

  /// Keep every filter editor visible in the bar.
  controls,
}

/// Renders a resource's filters and emits the combined predicate: each
/// active control contributes one typed [BeakFilter], AND-ed together
/// (`null` when nothing is active).
///
/// The list page builds this from `resource.effectiveFilters` — the declared
/// ones, or the ones the model's `filterable` columns imply — and re-queries
/// on every [onChanged]; hand-composing a page you wire it the same way:
///
/// ```dart
/// BeakFilterBar(
///   filters: resource.effectiveFilters,
///   onChanged: (combined) => filter.value = combined,
/// );
/// ```
class BeakFilterBar extends HookWidget {
  /// Creates the bar over [filters], reporting changes through
  /// [onChanged].
  const BeakFilterBar({
    required this.filters,
    required this.onChanged,
    this.dataSource,
    this.initialValues = const {},
    this.onFiltersChanged,
    this.onValidityChanged,
    this.presentation = BeakFilterBarPresentation.chips,
    this.stacked = false,
    this.countQuery,
    this.countQueryFor,
    this.advancedDescription,
    this.advancedColumns = 1,
    super.key,
  });

  /// The filter controls, in order.
  final List<BeakFilterDef> filters;

  /// Fires with the combined predicate on every change (`null` when no
  /// filter is active).
  final ValueChanged<BeakFilter?> onChanged;

  /// Source for relation choices; the containing panel supplies it by default.
  final BeakDataSource? dataSource;

  /// Applied predicates restored when opening a staged filter editor.
  final Map<String, BeakFilter> initialValues;

  /// Reports individual controls so a containing query can persist them.
  final ValueChanged<Map<String, BeakFilter>>? onFiltersChanged;

  /// Whether all typed filter editors currently parse successfully.
  final ValueChanged<bool>? onValidityChanged;

  /// Shows compact chips by default; choose [BeakFilterBarPresentation.controls]
  /// when the editors should stay visible without opening a chip.
  final BeakFilterBarPresentation presentation;

  /// Uses the available width in a vertically scrolling filter drawer.
  final bool stacked;

  /// Applied list scope used for option counts; draft choices remain staged.
  final BeakQuerySpec? countQuery;

  /// Number of advanced-filter columns when the drawer is wide enough.
  final int advancedColumns;

  /// Optional per-facet population, excluding its own editable predicate.
  final BeakQuerySpec Function(BeakFilterDef filter)? countQueryFor;

  /// Optional explanation beside the expandable advanced-filter heading.
  final String? advancedDescription;

  @override
  Widget build(BuildContext context) {
    final invalid = useState(const <String>{});
    final advancedOpen = useState(false);
    final editing = useState<String?>(null);
    final active = useState(initialValues);
    final controls = useState(<String, Object>{
      for (final def in filters)
        if (_initialControl(def, initialValues[def.key])
            case final Object value)
          def.key: value,
    });

    void apply(BeakFilterDef def, {BeakFilter? filter, Object? controlValue}) {
      final nextActive = {...active.value}..remove(def.key);
      if (filter != null) {
        nextActive[def.key] = filter;
      }
      active.value = nextActive;
      final nextControls = {...controls.value}..remove(def.key);
      if (controlValue != null) {
        nextControls[def.key] = controlValue;
      }
      controls.value = nextControls;
      onChanged(BeakFilter.allOf(nextActive.values.toList()));
      onFiltersChanged?.call(Map.unmodifiable(nextActive));
    }

    final children = <Widget>[
      for (final def in filters)
        SizedBox(
          width: stacked ? null : (def is BeakNumberRangeFilter ? 292 : 220),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _control(context, def, controls.value[def.key], apply, (valid) {
                final next = {...invalid.value};
                if (valid) {
                  next.remove(def.key);
                } else {
                  next.add(def.key);
                }
                invalid.value = next;
                onValidityChanged?.call(next.isEmpty);
              }),
              if ((def is BeakBoolFilter || def is BeakSelectFilter) &&
                  controls.value.containsKey(def.key))
                OiButton.ghost(
                  label: BeakLocalizations.of(context).clear,
                  onTap: () => apply(def),
                ),
            ],
          ),
        ),
    ];
    if (!stacked && presentation == BeakFilterBarPresentation.chips) {
      Widget chip(BeakFilterDef def) {
        final current = active.value[def.key];
        return OiPopover(
          label: BeakLocalizations.of(context).filterEditorLabel(def.label),
          open: editing.value == def.key,
          onClose: () => editing.value = null,
          anchor: OiFilterChip(
            label: def.label,
            value: current == null
                ? null
                : beakFilterSummary(context, def, current),
            selected: current != null,
            onTap: () =>
                editing.value = editing.value == def.key ? null : def.key,
            onRemove: current == null
                ? null
                : () {
                    editing.value = null;
                    final nextInvalid = {...invalid.value}..remove(def.key);
                    invalid.value = nextInvalid;
                    onValidityChanged?.call(nextInvalid.isEmpty);
                    apply(def);
                  },
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 280, maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _control(context, def, controls.value[def.key], apply, (
                valid,
              ) {
                final next = {...invalid.value};
                if (valid) {
                  next.remove(def.key);
                } else {
                  next.add(def.key);
                }
                invalid.value = next;
                onValidityChanged?.call(next.isEmpty);
              }),
            ),
          ),
        );
      }

      return Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final def in filters) chip(def),
          if (active.value.isNotEmpty)
            OiButton.ghost(
              size: OiButtonSize.small,
              label: BeakLocalizations.of(context).clearAll,
              onTap: () {
                active.value = const {};
                controls.value = const {};
                invalid.value = const {};
                editing.value = null;
                onValidityChanged?.call(true);
                onChanged(null);
                onFiltersChanged?.call(const {});
              },
            ),
        ],
      );
    }
    if (!stacked) {
      return Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.end,
        children: children,
      );
    }
    final primary = <Widget>[];
    final advanced = <Widget>[];
    for (var index = 0; index < filters.length; index++) {
      (filters[index].advanced ? advanced : primary).add(children[index]);
    }
    Widget sections(List<Widget> fields) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < fields.length; index++) ...[
          if (index > 0) ...[
            const SizedBox(height: 16),
            OiDivider(color: context.colors.borderSubtle),
            const SizedBox(height: 16),
          ],
          fields[index],
        ],
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sections(primary),
        if (advanced.isNotEmpty) ...[
          const SizedBox(height: 16),
          OiDivider(color: context.colors.borderSubtle),
          OiTappable(
            semanticLabel: BeakLocalizations.of(context).moreFilters,
            onTap: () => advancedOpen.value = !advancedOpen.value,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: [
                  OiIcon.decorative(
                    icon: advancedOpen.value
                        ? OiIcons.chevronDown
                        : OiIcons.chevronRight,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  OiLabel.body(BeakLocalizations.of(context).moreFilters),
                  if (advancedDescription case final String text) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: OiLabel.caption(
                        text,
                        color: context.colors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Keep mounted so collapsing never drops draft values or parse errors.
          Offstage(
            offstage: !advancedOpen.value,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 360
                    ? 1
                    : advancedColumns;
                if (columns == 1) return sections(advanced);
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    for (final field in advanced)
                      SizedBox(
                        width:
                            (constraints.maxWidth - 16 * (columns - 1)) /
                            columns,
                        child: field,
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  static Object? _initialControl(BeakFilterDef def, BeakFilter? filter) =>
      switch (def) {
        BeakChoiceFilter() => _chosenOptions(def, filter),
        BeakDateRangeFilter() ||
        BeakNumberRangeFilter() ||
        BeakSemanticRangeFilter() ||
        BeakSelectFilter() ||
        BeakBoolFilter() ||
        BeakTextFilter() ||
        BeakRelationSelectFilter() => _storedValue(def, filter),
      };

  /// The keys of the options whose predicate [filter] contains.
  static Set<String> _chosenOptions(BeakChoiceFilter def, BeakFilter? filter) {
    final predicates = filter is BeakOrFilter ? filter.filters : [?filter];
    return {
      for (final option in def.options)
        if (predicates.contains(option.filter)) option.key,
    };
  }

  /// What the control of [def] shows for [filter]: its endpoints for a
  /// conjunction of bounds, otherwise its single value.
  static Object? _storedValue(BeakFilterDef def, BeakFilter? filter) {
    if (filter case BeakAndFilter(:final filters)) {
      final lower = filters
          .whereType<BeakFieldFilter>()
          .where((f) => f.operator == BeakOperator.gte)
          .firstOrNull;
      final upper = filters
          .whereType<BeakFieldFilter>()
          .where(
            (f) =>
                f.operator == BeakOperator.lte || f.operator == BeakOperator.lt,
          )
          .firstOrNull;
      if (def is BeakDateRangeFilter) {
        if ((lower?.value.raw, upper?.value.raw) case (
          final DateTime start,
          final DateTime end,
        )) {
          return (
            start,
            upper?.operator == BeakOperator.lt
                ? end.subtract(const Duration(days: 1))
                : end,
          );
        }
      }
      return (lower?.value, upper?.value);
    }
    if (filter case BeakFieldFilter(:final value)) {
      if (def.column case final BeakEnumColumn<Enum> column) {
        return column.values
            .where((item) => item.name == value.raw)
            .firstOrNull;
      }
      return value.raw;
    }
    return null;
  }

  Widget _control(
    BuildContext context,
    BeakFilterDef def,
    Object? controlValue,
    void Function(BeakFilterDef def, {BeakFilter? filter, Object? controlValue})
    apply,
    ValueChanged<bool> validity,
  ) => switch (def) {
    BeakChoiceFilter() => _ChoiceFilterControl(
      def: def,
      source: dataSource,
      countQuery: countQueryFor?.call(def) ?? countQuery,
      selected: controlValue is Set<String> ? controlValue : const {},
      onChanged: (keys) => apply(
        def,
        controlValue: keys,
        filter: keys.isEmpty
            ? null
            : BeakOrFilter([
                for (final option in def.options)
                  if (keys.contains(option.key)) option.filter,
              ]),
      ),
    ),
    BeakSemanticRangeFilter() => BeakSemanticRangeControl(
      definition: def,
      initial: initialValues[def.key],
      onValidityChanged: validity,
      onChanged: (filter) => apply(def, filter: filter),
    ),
    BeakSelectFilter() => _select(def, controlValue, apply),
    BeakBoolFilter() => OiSelect<bool>(
      label: def.label,
      value: controlValue is bool ? controlValue : null,
      options: [
        OiSelectOption(value: true, label: BeakLocalizations.of(context).yes),
        OiSelectOption(value: false, label: BeakLocalizations.of(context).no),
      ],
      onChanged: (value) => apply(
        def,
        controlValue: value,
        filter: value == null
            ? null
            : BeakFieldFilter.forKey(
                def.key,
                BeakOperator.eq,
                BeakBoolValue(value),
              ),
      ),
    ),
    BeakNumberRangeFilter() => _NumberRangeControl(
      def: def,
      initial: initialValues[def.key],
      onChanged: (minimum, maximum) => apply(
        def,
        filter: BeakFilter.allOf([
          if (minimum != null)
            BeakFieldFilter.forKey(
              def.key,
              BeakOperator.gte,
              BeakValue.of(
                def.column is BeakIntColumn ? minimum.toInt() : minimum,
              ),
            ),
          if (maximum != null)
            BeakFieldFilter.forKey(
              def.key,
              BeakOperator.lte,
              BeakValue.of(
                def.column is BeakIntColumn ? maximum.toInt() : maximum,
              ),
            ),
        ]),
      ),
    ),
    BeakRelationSelectFilter() => _RelationFilterControl(
      def: def,
      dataSource: dataSource,
      initial: initialValues[def.key],
      onChanged: (record) => apply(
        def,
        controlValue: record,
        filter: record == null
            ? null
            : def.relationField.matches(
                BeakFieldFilter(
                  column: def.relationField.target.primaryKey,
                  operator: BeakOperator.eq,
                  value: BeakValue.of(
                    def.relationField.target.primaryKeyOf(record),
                  ),
                ),
              ),
      ),
    ),
    BeakTextFilter() => _TextFilterControl(
      label: def.label,
      initial: controlValue is String ? controlValue : '',
      onChanged: (text) {
        final String trimmed = text.trim();
        apply(
          def,
          controlValue: trimmed.isEmpty ? null : trimmed,
          filter: trimmed.isEmpty
              ? null
              : BeakFieldFilter.forKey(
                  def.key,
                  BeakOperator.contains,
                  BeakStringValue(trimmed),
                ),
        );
      },
    ),
    BeakDateRangeFilter() => OiDateRangePickerField(
      label: def.label,
      clearable: true,
      startDate: switch (controlValue) {
        (final DateTime start, DateTime _) => start,
        _ => null,
      },
      endDate: switch (controlValue) {
        (DateTime _, final DateTime end) => end,
        _ => null,
      },
      onChanged: (start, end) => apply(
        def,
        controlValue: (start, end),
        filter: BeakAndFilter([
          BeakFieldFilter.forKey(
            def.key,
            BeakOperator.gte,
            BeakDateTimeValue(DateTime(start.year, start.month, start.day)),
          ),
          BeakFieldFilter.forKey(
            def.key,
            BeakOperator.lt,
            BeakDateTimeValue(DateTime(end.year, end.month, end.day + 1)),
          ),
        ]),
      ),
      onCleared: () => apply(def),
    ),
  };

  Widget _select(
    BeakSelectFilter def,
    Object? controlValue,
    void Function(BeakFilterDef def, {BeakFilter? filter, Object? controlValue})
    apply,
  ) {
    if (def.column case final BeakEnumColumn<Enum> enumColumn) {
      return OiSelect<Enum>(
        label: def.label,
        value: switch (controlValue) {
          final Enum option => option,
          _ => null,
        },
        options: [
          for (final option in enumColumn.values)
            OiSelectOption(value: option, label: enumColumn.labelFor(option)),
        ],
        onChanged: (option) => apply(
          def,
          controlValue: option,
          filter: option == null
              ? null
              : BeakFieldFilter.forKey(
                  def.key,
                  BeakOperator.eq,
                  BeakStringValue(option.name),
                ),
        ),
      );
    }
    return Builder(
      builder: (context) =>
          OiLabel.caption(BeakLocalizations.of(context).unavailable),
    );
  }
}
