import 'package:beak_core/beak_core.dart';
import 'package:signals/signals.dart';

import 'beak_view_model.dart';

/// The state of one read a surface draws: the last value read, why the last
/// attempt failed, and whether a read is running.
///
/// The read it runs is a repository call, so a failure arrives as a
/// [BeakErr] and this view model never catches. A newer [load] supersedes an
/// older one: the older answer is dropped, so a slow read never overwrites a
/// fresh one. A failed read keeps the previous [data], so a surface never says
/// "nothing here" about a read that did not happen.
///
/// Widgets use it through `useBeakRead`, which loads again when its keys or the
/// read table's data change.
///
/// ```dart
/// final orders = BeakReadViewModel<List<BeakRecord>>(const []);
/// await orders.load(
///   () async => (await repository.query(spec)).map((page) => page.items),
/// );
/// orders.data.value; // the orders read, or still `const []` after a failure
/// ```
// --8<-- [start:BeakReadViewModel]
final class BeakReadViewModel<T> extends BeakViewModel {
  /// Creates the state of a read that shows [initial] until it answers.
  BeakReadViewModel(T initial) : _initial = initial;

  final T _initial;
  late final Signal<T> _data = ownedSignal(_initial);
  late final Signal<BeakException?> _failure = ownedSignal(null);
  late final Signal<bool> _isLoading = ownedSignal(false);
  late final Signal<bool> _hasData = ownedSignal(false);
  Future<BeakResult<T>> Function()? _read;
  int _version = 0;

  /// What the last successful read (or [replace]) produced; the initial value
  /// until then.
  ReadonlySignal<T> get data => _data;

  /// Why the last read failed, or `null` once a read succeeds.
  ReadonlySignal<BeakException?> get failure => _failure;

  /// Whether a read is running.
  ReadonlySignal<bool> get isLoading => _isLoading;

  /// Whether [data] holds an answer rather than the initial value.
  ReadonlySignal<bool> get hasData => _hasData;

  /// Runs [read] and shows its answer, unless a later [load] started first.
  Future<void> load(Future<BeakResult<T>> Function() read) async {
    _read = read;
    final version = ++_version;
    _isLoading.value = true;
    final result = await read();
    if (isDisposed || version != _version) return;
    batch(() {
      switch (result) {
        case BeakOk(:final value):
          _data.value = value;
          _hasData.value = true;
          _failure.value = null;
        case BeakErr(:final error):
          _failure.value = error;
      }
      _isLoading.value = false;
    });
  }

  /// Runs the last read again; does nothing before the first [load].
  Future<void> reload() async {
    if (_read case final read?) await load(read);
  }

  /// Shows [value] as read, for a confirmed write the surface mirrors before
  /// its next read lands.
  void replace(T value) {
    batch(() {
      _data.value = value;
      _hasData.value = true;
    });
  }
}
// --8<-- [end:BeakReadViewModel]
