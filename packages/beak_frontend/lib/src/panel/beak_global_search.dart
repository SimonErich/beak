import 'package:beak_core/beak_core.dart';
import 'package:obers_ui/obers_ui.dart';

import '../data/beak_resource_repository.dart';
import '../localization/beak_localizations.dart';
import 'beak_panel_access.dart';
import 'beak_panel_config.dart';
import 'beak_routes.dart';

/// Successful matches and independently retryable resource failures.
final class BeakResourceSearchResult {
  /// Collects one search across every visible resource.
  const BeakResourceSearchResult({
    this.items = const [],
    this.errors = const {},
  });

  /// Navigable record matches. Failures never masquerade as records.
  final List<OiSearchResult> items;

  /// Safe resource-label to error mapping; successful resources remain visible.
  final Map<String, BeakException> errors;
}

/// Searches visible resources using generated or explicitly configured paths.
///
/// Text uses substring matching. Numbers and booleans use typed equality;
/// enum names/labels and ISO calendar dates also produce typed predicates.
/// Paths through collections are evaluated by the provider as relation filters.
/// A boolean column also matches the [strings] words for yes and no.
Future<BeakResourceSearchResult> beakSearchResourcePage(
  BeakPanelConfig config,
  BeakDataSource dataSource,
  String term, {
  required BeakPanelAccess access,
  BeakLocalizations strings = BeakLocalizations.english,
}) async {
  final trimmed = term.trim();
  if (trimmed.isEmpty) return const BeakResourceSearchResult();
  final results = await Future.wait([
    for (final resource in config.navigationResources)
      if (resource.isVisibleTo(access))
        () async {
          final fields = resource.globalSearchSources.isEmpty
              ? [
                  for (final column in resource.model.columns)
                    if (column.searchable) (column, column.key),
                ]
              : [
                  for (final field
                      in resource.globalSearchSources
                          .whereType<BeakScalarField<Object>>())
                    (field.column, field.qualifiedKey),
                ];
          if (fields.isEmpty) return const BeakResourceSearchResult();
          final predicates = <BeakFilter>[];
          for (final (column, key) in fields) {
            if (column.semantic.kind == BeakSemanticKind.password) {
              return BeakResourceSearchResult(
                errors: {
                  resource.effectiveLabel: BeakConfigurationException(
                    'Password column "$key" cannot be searched.',
                  ),
                },
              );
            }
            if (column.semantic.hasCodec && column is! BeakJsonColumn) {
              final Object? parsed = switch (column.semantic.kind) {
                BeakSemanticKind.exactDecimal || BeakSemanticKind.money =>
                  BeakDecimal.tryParse(trimmed, scale: column.semantic.scale),
                BeakSemanticKind.calendarDate => BeakDate.tryParse(trimmed),
                BeakSemanticKind.time => BeakTime.tryParse(trimmed),
                BeakSemanticKind.duration => int.tryParse(trimmed),
                _ => null,
              };
              if (parsed != null) {
                predicates.add(
                  BeakFieldFilter.forKey(
                    key,
                    BeakOperator.eq,
                    column.semantic.encode(parsed),
                  ),
                );
              }
              continue;
            }
            BeakFieldFilter predicate(BeakOperator op, Object? value) =>
                BeakFieldFilter.forKey(key, op, BeakValue.of(value));
            switch (column) {
              case BeakStringColumn() ||
                  BeakTextColumn() ||
                  BeakRichTextColumn():
                predicates.add(predicate(BeakOperator.contains, trimmed));
              case BeakIntColumn():
                if (int.tryParse(trimmed) case final int value) {
                  predicates.add(predicate(BeakOperator.eq, value));
                }
              case BeakDecimalColumn():
                if (double.tryParse(trimmed) case final double value
                    when value.isFinite) {
                  predicates.add(predicate(BeakOperator.eq, value));
                }
              case BeakBoolColumn():
                final word = trimmed.toLowerCase();
                final value = switch (word) {
                  'true' => true,
                  'false' => false,
                  _ when word == strings.yes.toLowerCase() => true,
                  _ when word == strings.no.toLowerCase() => false,
                  _ => null,
                };
                if (value != null) {
                  predicates.add(predicate(BeakOperator.eq, value));
                }
              case BeakEnumColumn<Enum>():
                for (final value in column.values) {
                  if (value.name.toLowerCase().contains(
                        trimmed.toLowerCase(),
                      ) ||
                      column
                          .labelFor(value)
                          .toLowerCase()
                          .contains(trimmed.toLowerCase())) {
                    predicates.add(predicate(BeakOperator.eq, value.name));
                  }
                }
              case BeakDateTimeColumn():
                final date = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)
                    ? DateTime.tryParse(trimmed)
                    : null;
                if (date != null) {
                  predicates.add(
                    BeakAndFilter([
                      predicate(BeakOperator.gte, date),
                      predicate(
                        BeakOperator.lt,
                        DateTime(date.year, date.month, date.day + 1),
                      ),
                    ]),
                  );
                }
              default:
                break;
            }
          }
          if (predicates.isEmpty) return const BeakResourceSearchResult();
          final onlyText = fields.every(
            (field) =>
                !field.$1.semantic.hasCodec &&
                (field.$1 is BeakStringColumn ||
                    field.$1 is BeakTextColumn ||
                    field.$1 is BeakRichTextColumn),
          );
          final result = await BeakResourceRepository(dataSource).query(
            BeakQuerySpec(
              table: resource.model.table,
              search: onlyText
                  ? BeakSearch(trimmed, [for (final field in fields) field.$2])
                  : null,
              filter: onlyText ? null : BeakOrFilter(predicates),
              pagination: const BeakPagination(perPage: 5),
            ),
          );
          if (result case BeakErr(:final error)) {
            return BeakResourceSearchResult(
              errors: {resource.effectiveLabel: error},
            );
          }
          final records = switch (result) {
            BeakOk(:final value) => value.items,
            BeakErr() => const <BeakRecord>[],
          };
          return BeakResourceSearchResult(
            items: [
              for (final record in records)
                if (resource.model.primaryKeyOf(record) case final Object id)
                  OiSearchResult(
                    id: BeakRoutes.show(resource.model.table, id),
                    title:
                        record[resource.model.displayColumnKey]?.raw
                            ?.toString() ??
                        id.toString(),
                    subtitle: resource.effectiveLabel,
                  ),
            ],
          );
        }(),
  ]);
  return BeakResourceSearchResult(
    items: [for (final group in results) ...group.items],
    errors: {for (final group in results) ...group.errors},
  );
}

/// Record-only convenience search; use [beakSearchResourcePage] to show errors.
Future<List<OiSearchResult>> beakSearchResources(
  BeakPanelConfig config,
  BeakDataSource dataSource,
  String term, {
  required BeakPanelAccess access,
  BeakLocalizations strings = BeakLocalizations.english,
}) async => (await beakSearchResourcePage(
  config,
  dataSource,
  term,
  access: access,
  strings: strings,
)).items;
