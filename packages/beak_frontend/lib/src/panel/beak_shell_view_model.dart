import 'package:beak_core/beak_core.dart';
import 'package:signals/signals.dart';

import '../data/beak_resource_repository.dart';
import '../query/beak_query_controller.dart';
import '../state/beak_read_view_model.dart';
import '../state/beak_view_model.dart';
import 'beak_navigation.dart';
import 'beak_resource.dart';
import 'beak_resource_screen.dart';

/// A navigation destination whose count the shell shows, with the resource it
/// lists.
typedef BeakCountedDestination = ({
  BeakNavigationItem item,
  BeakResource resource,
});

/// Owns what the panel shell reads for itself: the record of the page being
/// shown, so the breadcrumb can name it, and the live counts of the
/// destinations that show one.
final class BeakShellViewModel extends BeakViewModel {
  /// Reads through [dataSource].
  BeakShellViewModel(BeakDataSource dataSource)
    : _repository = BeakResourceRepository(dataSource);

  final BeakResourceRepository _repository;
  final BeakReadViewModel<BeakRecord?> _record = BeakReadViewModel(null);
  final BeakReadViewModel<Map<String, int?>> _counts = BeakReadViewModel(
    const {},
  );

  /// The record the shell fetched for the current page, or `null`.
  ReadonlySignal<BeakRecord?> get record => _record.data;

  /// The count of each counted destination by route; a count that is loading
  /// or failed is missing rather than zero.
  ReadonlySignal<Map<String, int?>> get counts => _counts.data;

  /// Fetches record [id] of [resource], or clears the record when there is
  /// nothing to fetch.
  Future<void> loadRecord(BeakResource? resource, String? id) {
    _record.replace(null);
    if (resource == null || id == null) return Future.value();
    return _record.load(
      () async => (await _repository.getOne(
        resource.model.table,
        id,
      )).map((record) => record),
    );
  }

  /// Counts the rows each of [destinations] lists, forgetting the previous
  /// counts first.
  Future<void> loadCounts(List<BeakCountedDestination> destinations) {
    _counts.replace(const {});
    return _counts.load(
      () async => BeakOk(
        Map.fromEntries(await Future.wait(destinations.map(_countOf))),
      ),
    );
  }

  Future<MapEntry<String, int?>> _countOf(BeakCountedDestination entry) async {
    final (:item, :resource) = entry;
    final screen = resource.screenFor(BeakScreenRole.list);
    final list = screen is BeakTableScreen ? screen : null;
    final definition = list?.definition;
    final controller = BeakQueryController(
      model: resource.model,
      base: list?.query,
      presets: definition?.presets ?? const [],
      initial: BeakQueryState(
        preset: (item.preset ?? definition?.initialPreset)?.key,
      ),
    );
    final spec = controller.query.paginate(page: 1, perPage: 1);
    controller.dispose();
    return MapEntry(item.route, switch (await _repository.query(spec)) {
      BeakOk(:final value) => value.total,
      BeakErr() => null,
    });
  }

  @override
  void dispose() {
    _record.dispose();
    _counts.dispose();
    super.dispose();
  }
}
