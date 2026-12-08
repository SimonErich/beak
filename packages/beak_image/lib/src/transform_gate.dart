import 'dart:async';
import 'dart:collection';

/// Admits at most [maxConcurrent] tasks at a time; the rest wait their turn
/// in arrival order.
///
/// A decoded image holds its whole bitmap in memory, so the number of
/// transforms running at once is what bounds the memory uploads can claim.
/// `ImageTransformRunner` asks [transformGateOf] for the gate of its instance.
final class TransformGate {
  /// Creates a gate admitting [maxConcurrent] tasks at once.
  TransformGate(this.maxConcurrent);

  /// The most tasks running at the same time.
  final int maxConcurrent;

  int _active = 0;
  final Queue<Completer<void>> _waiting = Queue<Completer<void>>();

  /// How many tasks are running now.
  int get active => _active;

  /// How many tasks wait for a free slot.
  int get waiting => _waiting.length;

  /// Runs [task] once a slot is free, and frees the slot when it settles,
  /// whether it returns or throws.
  Future<T> run<T>(Future<T> Function() task) async {
    if (_active < maxConcurrent) {
      _active++;
    } else {
      final Completer<void> turn = Completer<void>();
      _waiting.add(turn);
      // The finishing task hands its slot over, so [_active] already counts
      // this one when the turn comes.
      await turn.future;
    }
    try {
      return await task();
    } finally {
      if (_waiting.isEmpty) {
        _active--;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }
}

final Expando<TransformGate> _gates = Expando<TransformGate>(
  'beak_image transform gates',
);

/// The gate [owner] runs its transforms through, created on first use with
/// room for [maxConcurrent] tasks.
///
/// One gate per owner instance: `const` runners built with the same
/// arguments are one instance, so they share a gate and their limit holds
/// across the whole process.
TransformGate transformGateOf(Object owner, int maxConcurrent) =>
    _gates[owner] ??= TransformGate(maxConcurrent);
