import 'package:beak_core/beak_core.dart';

import '../data/beak_resource_repository.dart';
import 'beak_filter_def.dart';

/// The reads behind the filter controls, through the repository: the options a
/// relation filter offers, the record it shows as selected, and the counts a
/// choice filter shows beside its options.
final class BeakFilterReads {
  /// Reads through [source].
  BeakFilterReads(this._source) : _repository = BeakResourceRepository(_source);

  final BeakDataSource _source;
  final BeakResourceRepository _repository;

  /// The records of [def]'s target that match [term], within the scope of the
  /// filter's option query; every option for a blank term.
  Future<BeakResult<List<BeakRecord>>> searchOptions(
    BeakRelationSelectFilter def,
    String term,
  ) async {
    final base = def.options?.query ?? def.relationField.options().query;
    final trimmed = term.trim();
    final result = await _repository.query(
      base.replacingSearch(
        trimmed.isEmpty
            ? null
            : BeakSearch(
                trimmed,
                def.relationField.relation.effectiveSearchColumnKeys,
              ),
      ),
    );
    return result.map((page) => page.items);
  }

  /// The record of [def]'s target with [id].
  Future<BeakResult<BeakRecord>> option(
    BeakRelationSelectFilter def,
    Object id,
  ) => _repository.getOne(def.relationField.target.table, id);

  /// How many rows of [query] each of [def]'s options matches, by option key.
  ///
  /// Empty when the source cannot summarize; an option whose count could not
  /// be read is missing.
  Future<Map<String, num>> choiceCounts(
    BeakChoiceFilter def,
    BeakQuerySpec query,
  ) async {
    final summaries = switch (_source) {
      final BeakSummaryDataSource source => source,
      _ => null,
    };
    if (summaries == null) return const {};
    final counts = <String, num>{};
    for (var start = 0; start < def.options.length; start += 8) {
      final choices = def.options.skip(start).take(8).toList();
      final measures = [
        for (var i = 0; i < choices.length; i++)
          BeakSummaryMeasure.count(
            'facet_${start + i}',
            filter: choices[i].filter,
          ),
      ];
      final result = await _repository.run(
        () => summaries.summary(
          def.field.model.summary(measures: measures).withQuery(query),
        ),
      );
      if (result case BeakOk(:final value) when value.rows.isNotEmpty) {
        for (var i = 0; i < choices.length; i++) {
          final count = value.rows.first.valueOf(measures[i]);
          if (count != null) counts[choices[i].key] = count;
        }
      }
    }
    return counts;
  }
}
