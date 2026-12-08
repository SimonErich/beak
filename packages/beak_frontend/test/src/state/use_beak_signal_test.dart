import 'package:beak_frontend/src/state/use_beak_signal.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:signals/signals.dart';

void main() {
  testWidgets('a widget rebuilds with each value of the signal', (
    tester,
  ) async {
    final count = signal(1);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: HookBuilder(
          builder: (context) => Text('${useBeakSignal(count)}'),
        ),
      ),
    );
    expect(find.text('1'), findsOneWidget);

    count.value = 2;
    await tester.pump();
    expect(find.text('2'), findsOneWidget);
  });
}
