import 'dart:async';

import 'package:beak_core/beak_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:signals/signals.dart';

import '../data/beak_data_changes.dart';
import 'beak_read_view_model.dart';

/// One build's view of a read started by [useBeakRead].
final class BeakRead<T> {
  /// Captures the read's state for one build.
  const BeakRead({
    required this.data,
    required this.failure,
    required this.isLoading,
    required this.hasData,
    required this.retry,
    required this.replace,
  });

  /// What the last successful read produced; the initial value until then.
  final T data;

  /// Why the last read failed, or `null` when it did not. The previous [data]
  /// stays while a failure is shown.
  final BeakException? failure;

  /// Whether a read is running.
  final bool isLoading;

  /// Whether [data] holds an answer rather than the initial value.
  final bool hasData;

  /// Reads again, for a Retry control.
  final VoidCallback retry;

  /// Shows a value as read, for a confirmed write the surface mirrors before
  /// its next read lands.
  final ValueChanged<T> replace;
}

/// Runs [read] through a [BeakReadViewModel] owned by the calling widget and
/// rebuilds the widget with each answer.
///
/// [read] is a repository call, so a failure arrives as a [BeakErr]. It runs
/// on the first build and again whenever [keys] change by value, whenever
/// [source] confirms a write to [table] (to any table when [table] is null),
/// and on [BeakRead.retry]. Without a [source], only a change of [keys] reads
/// again. Until the first answer the widget sees [initial].
///
/// Key the read on the values it depends on, not on objects rebuilt with the
/// widget: a block or spec constructed inside `build` is a new object on every
/// rebuild, so key on the spec itself (it compares by value) or on the
/// record's table and id.
///
/// ```dart
/// final orders = useBeakRead(
///   () async => (await repository.query(spec)).map((page) => page.items),
///   initial: const <BeakRecord>[],
///   keys: [spec],
///   source: dataSource,
///   table: spec.table,
/// );
/// if (orders.failure case final failure?) return ErrorRow(failure, orders.retry);
/// ```
// --8<-- [start:useBeakRead]
BeakRead<T> useBeakRead<T>(
  Future<BeakResult<T>> Function() read, {
  required T initial,
  List<Object?> keys = const [],
  BeakDataSource? source,
  String? table,
}) {
  final viewModel = useMemoized(() => BeakReadViewModel<T>(initial));
  useEffect(() => viewModel.dispose, [viewModel]);
  final changes = useState(0);
  useEffect(() {
    var watching = false;
    return effect(() {
      viewModel.data.value;
      viewModel.failure.value;
      viewModel.isLoading.value;
      viewModel.hasData.value;
      if (watching) {
        changes.value++;
      }
      watching = true;
    });
  }, [viewModel]);
  final revision = useBeakDataRevision(source, table: table);
  useEffect(() {
    unawaited(viewModel.load(read));
    return null;
  }, [...keys, revision]);
  return BeakRead(
    data: viewModel.data.value,
    failure: viewModel.failure.value,
    isLoading: viewModel.isLoading.value,
    hasData: viewModel.hasData.value,
    retry: () => unawaited(viewModel.reload()),
    replace: viewModel.replace,
  );
}
// --8<-- [end:useBeakRead]
