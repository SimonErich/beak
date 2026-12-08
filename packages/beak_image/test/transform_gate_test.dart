import 'dart:async';

import 'package:beak_image/src/transform_gate.dart';
import 'package:test/test.dart';

void main() {
  group('TransformGate', () {
    test('runs at most maxConcurrent tasks and queues the rest', () async {
      final TransformGate gate = TransformGate(2);
      final List<Completer<int>> work = [
        for (var i = 0; i < 5; i++) Completer<int>(),
      ];
      final List<int> started = [];
      final List<Future<int>> results = [
        for (var i = 0; i < 5; i++)
          gate.run(() {
            started.add(i);
            return work[i].future;
          }),
      ];
      await pumpEventQueue();
      expect(started, [0, 1]);
      expect(gate.active, 2);
      expect(gate.waiting, 3);

      work[1].complete(1);
      await pumpEventQueue();
      expect(started, [0, 1, 2]);
      expect(gate.active, 2);
      expect(gate.waiting, 2);

      for (var i = 0; i < 5; i++) {
        if (!work[i].isCompleted) {
          work[i].complete(i);
        }
        await pumpEventQueue();
        expect(gate.active, lessThanOrEqualTo(2));
      }
      expect(await Future.wait(results), [0, 1, 2, 3, 4]);
      expect(started, [0, 1, 2, 3, 4]);
      expect(gate.active, 0);
      expect(gate.waiting, 0);
    });

    test('a task that throws frees its slot for the next', () async {
      final TransformGate gate = TransformGate(1);
      final Future<int> failing = gate.run<int>(
        () async => throw StateError('codec failed'),
      );
      final Future<int> next = gate.run(() async => 7);
      await expectLater(failing, throwsStateError);
      expect(await next, 7);
      expect(gate.active, 0);
    });

    test('transformGateOf keeps one gate per owner', () {
      final Object first = Object();
      final Object second = Object();
      expect(transformGateOf(first, 2), same(transformGateOf(first, 2)));
      expect(
        transformGateOf(first, 2),
        isNot(same(transformGateOf(second, 2))),
      );
    });
  });
}
