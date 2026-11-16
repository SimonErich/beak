import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../common/use_beak_hour.dart';
import '../data/beak_data_changes.dart';
import '../data/beak_relation_loads.dart';
import '../data/beak_resource_repository.dart';
import '../di/beak_locator.dart';
import '../panel/beak_panel_access.dart';
import 'beak_attention_source.dart';

/// What [useBeakAttention] has loaded.
final class BeakAttentionState {
  /// Creates a state.
  const BeakAttentionState({
    required this.items,
    required this.total,
    required this.loading,
    required this.error,
    required this.retry,
  });

  /// The first rows, most urgent source first.
  final List<BeakAttentionItem> items;

  /// How many records need attention across every source.
  final int total;

  /// Whether the first load is still running.
  final bool loading;

  /// Why the last load failed, if it did.
  final BeakException? error;

  /// Loads again after a failure.
  final VoidCallback retry;
}

/// Loads the first [limit] records of [sources] and their total, again after
/// every write the panel's data source reports.
BeakAttentionState useBeakAttention(
  BuildContext context,
  List<BeakAttentionSource> sources, {
  required int limit,
}) {
  final source = beakDependencies(context)<BeakDataSource>();
  final access = BeakPanelAccess.of(context);
  // A source the account may not read is left out, not reported as an error.
  final readable = useMemoized(
    () => [
      for (final attention in sources)
        if (access.canRead(attention.model)) attention,
    ],
    [sources, access],
  );
  final revision = useBeakDataRevision(source);
  // Relative filters resolve on every load; the day changing is a reason to
  // load again.
  final today = useBeakHour();
  final day = DateTime(today.year, today.month, today.day);
  final attempt = useState(0);
  final loaded = useState<({List<BeakAttentionItem> items, int total})?>(null);
  final error = useState<BeakException?>(null);
  useEffect(() {
    var active = true;
    BeakResourceRepository(
      source,
    ).run(() => _load(source, readable, limit)).then((result) {
      if (!active) return;
      switch (result) {
        case BeakOk(:final value):
          loaded.value = value;
          error.value = null;
        case BeakErr(error: final failure):
          error.value = failure;
      }
    });
    return () => active = false;
  }, [source, readable, limit, revision, day, attempt.value]);
  return BeakAttentionState(
    items: loaded.value?.items ?? const [],
    total: loaded.value?.total ?? 0,
    loading: loaded.value == null && error.value == null,
    error: error.value,
    retry: () => attempt.value++,
  );
}

Future<({List<BeakAttentionItem> items, int total})> _load(
  BeakDataSource source,
  List<BeakAttentionSource> sources,
  int limit,
) async {
  final pages = await Future.wait([
    for (final attention in sources)
      source.query(
        beakWithFieldLoads(
          attention.model.query(
            filter: attention.filter,
            sorts: attention.sorts,
            pagination: BeakPagination(perPage: limit),
          ),
          attention.dependencies,
        ),
      ),
  ]);
  return (
    items: [
      for (var i = 0; i < sources.length; i++)
        for (final record in pages[i].items)
          BeakAttentionItem(source: sources[i], record: record),
    ].take(limit).toList(),
    total: pages.fold(0, (sum, page) => sum + page.total),
  );
}
