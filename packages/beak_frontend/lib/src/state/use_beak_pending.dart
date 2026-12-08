import 'package:flutter_hooks/flutter_hooks.dart';

/// One build's view of a guard made by [useBeakPending].
final class BeakPending {
  /// Captures the guard for one build.
  const BeakPending({required this.isPending, required this.run});

  /// Whether a task started through [run] is still running.
  final bool isPending;

  /// Runs a task unless one is already running; a second call while the first
  /// is pending does nothing, so a double tap acts once.
  final Future<void> Function(Future<void> Function() task) run;
}

/// A guard that keeps one control's asynchronous intent from running twice at
/// once, and tells the control while it runs (to show progress or disable it).
///
/// ```dart
/// final pending = useBeakPending();
/// OiButton.primary(
///   label: action.label,
///   loading: pending.isPending,
///   onTap: () => pending.run(() => action.onRun(ids)),
/// );
/// ```
BeakPending useBeakPending() {
  final pending = useState(false);
  final context = useContext();
  Future<void> run(Future<void> Function() task) async {
    if (pending.value) return;
    pending.value = true;
    try {
      await task();
    } finally {
      if (context.mounted) pending.value = false;
    }
  }

  return BeakPending(isPending: pending.value, run: run);
}
