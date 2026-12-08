import 'package:beak_core/beak_core.dart';

import '../data/beak_resource_repository.dart';
import '../formatting/beak_formatting.dart';
import '../query/beak_list_export.dart';
import '../state/beak_view_model.dart';

/// The reads a resource list performs when someone acts on rows: it fetches
/// the full records an action receives, downloads an export and builds the
/// draft of a duplicate, all through the repository so a failure arrives as a result.
final class BeakResourceListViewModel extends BeakViewModel {
  /// Acts on rows of [model] held by [dataSource].
  BeakResourceListViewModel(this.model, this.dataSource)
    : _repository = BeakResourceRepository(dataSource);

  /// The model the list shows.
  final BeakModel model;

  /// The source the rows come from.
  final BeakDataSource dataSource;

  final BeakResourceRepository _repository;

  /// The full records with [ids], in one read.
  Future<BeakResult<List<BeakRecord>>> recordsOf(List<Object> ids) async =>
      ids.length == 1
      ? (await _repository.getOne(
          model.table,
          ids.single,
        )).map((record) => [record])
      : await _repository.batchGet(model.table, ids);

  /// Downloads [export] of [query], which already carries the selection's
  /// filter.
  Future<BeakResult<void>> download(
    BeakListExport export,
    BeakQuerySpec query,
    BeakFormatting formatting,
  ) => _repository.run(
    () => export.download(
      query: query,
      model: model,
      source: dataSource,
      formatting: formatting,
    ),
  );

  /// The draft of a copy of the record with [id], shaped by [spec] over the
  /// metadata in [registry].
  Future<BeakResult<BeakDuplicateDraft>> duplicate(
    BeakModelRegistry registry,
    Object id,
    BeakDuplicationSpec spec,
  ) => _repository.run(
    () =>
        BeakRecordDuplicator(source: dataSource, registry: registry).duplicate(
          model,
          BeakRecord(values: {model.primaryKey.key: BeakValue.of(id)}),
          saveId: 'duplicate-${DateTime.now().microsecondsSinceEpoch}',
          spec: spec,
        ),
  );
}
