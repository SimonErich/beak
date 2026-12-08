import 'dart:async';

import 'package:beak_frontend/src/state/use_beak_pending.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Button extends HookWidget {
  const _Button({required this.task});

  final Future<void> Function() task;

  @override
  Widget build(BuildContext context) {
    final pending = useBeakPending();
    return Directionality(
      textDirection: TextDirection.ltr,
      child: GestureDetector(
        onTap: () => pending.run(task),
        child: Text(pending.isPending ? 'running' : 'idle'),
      ),
    );
  }
}

void main() {
  testWidgets('a second tap while the first runs does nothing', (tester) async {
    var runs = 0;
    final done = Completer<void>();
    await tester.pumpWidget(
      _Button(
        task: () {
          runs++;
          return done.future;
        },
      ),
    );
    await tester.tap(find.text('idle'));
    await tester.pumpAndSettle();
    expect(find.text('running'), findsOneWidget);
    await tester.tap(find.text('running'));
    await tester.pumpAndSettle();
    expect(runs, 1);

    done.complete();
    await tester.pumpAndSettle();
    expect(find.text('idle'), findsOneWidget);
    await tester.tap(find.text('idle'));
    await tester.pumpAndSettle();
    expect(runs, 2);
  });

  testWidgets('a task that ends after unmount leaves no error', (tester) async {
    final done = Completer<void>();
    await tester.pumpWidget(_Button(task: () => done.future));
    await tester.tap(find.text('idle'));
    await tester.pumpWidget(const SizedBox());
    done.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
