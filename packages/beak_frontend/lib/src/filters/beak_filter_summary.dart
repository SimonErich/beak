import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';

import '../formatting/beak_formatting.dart';
import '../localization/beak_localizations.dart';
import 'beak_filter_def.dart';
import 'beak_semantic_range_control.dart';

/// A concise, localized label for the predicate currently shown by a filter
/// chip. Shared by ordinary resource filters and the composed list toolbar.
///
/// Switches over every [BeakFilterDef] variant, so a new variant must say how
/// it is summarized.
String beakFilterSummary(
  BuildContext context,
  BeakFilterDef definition,
  BeakFilter filter,
) {
  final strings = BeakLocalizations.of(context);
  final formatting = BeakFormatting.of(context);
  String display(BeakValue? value) => value == null
      ? '…'
      : formatting.formatCell(
          definition.column,
          BeakRecord(values: {definition.column.key: value}),
        );
  final String plain = switch (filter) {
    BeakFieldFilter(:final value) => display(value),
    _ => strings.filterActive,
  };
  return switch (definition) {
    BeakChoiceFilter() => _choiceSummary(definition, filter),
    BeakSemanticRangeFilter() => _semanticRangeSummary(
      definition,
      filter,
      display,
    ),
    BeakDateRangeFilter() when filter is BeakAndFilter => _dateRangeSummary(
      filter,
      display,
      strings,
    ),
    BeakNumberRangeFilter() => _numberRangeSummary(filter, display) ?? plain,
    BeakDateRangeFilter() ||
    BeakSelectFilter() ||
    BeakBoolFilter() ||
    BeakTextFilter() ||
    BeakRelationSelectFilter() => plain,
  };
}

String _choiceSummary(BeakChoiceFilter definition, BeakFilter filter) {
  final clauses = filter is BeakOrFilter ? filter.filters : [filter];
  return [
    for (final choice in definition.options)
      if (clauses.contains(choice.filter)) choice.label,
  ].join(', ');
}

String _semanticRangeSummary(
  BeakSemanticRangeFilter definition,
  BeakFilter filter,
  String Function(BeakValue?) display,
) {
  final semantic = definition.column.semantic;
  final bounds = beakFilterRange(filter);
  final lower = semantic.tryDecode(bounds.$1);
  final upper = semantic.tryDecode(bounds.$2);
  for (final preset in definition.presets) {
    if (preset.lower == lower && preset.upper == upper) return preset.label;
  }
  final lowerLabel = definition.presets
      .where((preset) => preset.lower == lower && preset.lower == preset.upper)
      .firstOrNull
      ?.label;
  return '${lowerLabel ?? display(bounds.$1)} – ${display(bounds.$2)}';
}

String _dateRangeSummary(
  BeakAndFilter filter,
  String Function(BeakValue?) display,
  BeakLocalizations strings,
) {
  final lower = filter.filters
      .whereType<BeakFieldFilter>()
      .where((clause) => clause.operator == BeakOperator.gte)
      .firstOrNull;
  final upper = filter.filters
      .whereType<BeakFieldFilter>()
      .where(
        (clause) =>
            clause.operator == BeakOperator.lt ||
            clause.operator == BeakOperator.lte,
      )
      .firstOrNull;
  final upperValue = upper?.value;
  final inclusiveUpper = switch (upperValue?.raw) {
    final DateTime end when upper?.operator == BeakOperator.lt =>
      BeakDateTimeValue(end.subtract(const Duration(days: 1))),
    _ => upperValue,
  };
  if (lower == null) return strings.filterThrough(display(inclusiveUpper));
  if (inclusiveUpper == null) return strings.filterFrom(display(lower.value));
  return '${display(lower.value)} – ${display(inclusiveUpper)}';
}

String? _numberRangeSummary(
  BeakFilter filter,
  String Function(BeakValue?) display,
) {
  final (lower, upper) = beakFilterRange(filter);
  return switch ((lower, upper)) {
    (final BeakValue low, final BeakValue high) =>
      '${display(low)} – ${display(high)}',
    (final BeakValue low, null) => '≥ ${display(low)}',
    (null, final BeakValue high) => '≤ ${display(high)}',
    (null, null) => null,
  };
}
