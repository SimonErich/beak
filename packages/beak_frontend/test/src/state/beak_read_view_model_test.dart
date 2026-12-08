import 'dart:async';

import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a read shows its answer and clears an earlier failure', () async {
    final viewModel = BeakReadViewModel<int>(0);
    addTearDown(viewModel.dispose);
    expect((viewModel.data.value, viewModel.hasData.value), (0, false));

    await viewModel.load(
      () async => const BeakErr(BeakNotFoundException('gone')),
    );
    expect(viewModel.failure.value, isA<BeakNotFoundException>());
    expect((viewModel.data.value, viewModel.hasData.value), (0, false));

    await viewModel.load(() async => const BeakOk(3));
    expect(viewModel.failure.value, isNull);
    expect((viewModel.data.value, viewModel.hasData.value), (3, true));
    expect(viewModel.isLoading.value, isFalse);
  });

  test('a failed read keeps what was read before', () async {
    final viewModel = BeakReadViewModel<int>(0);
    addTearDown(viewModel.dispose);
    await viewModel.load(() async => const BeakOk(7));
    await viewModel.load(
      () async => const BeakErr(BeakTransportException('offline')),
    );
    expect(viewModel.data.value, 7);
    expect(viewModel.failure.value, isA<BeakTransportException>());
  });

  test('a later load wins over a slower earlier one', () async {
    final viewModel = BeakReadViewModel<String>('');
    addTearDown(viewModel.dispose);
    final slow = Completer<BeakResult<String>>();
    final first = viewModel.load(() => slow.future);
    expect(viewModel.isLoading.value, isTrue);
    await viewModel.load(() async => const BeakOk('fresh'));
    slow.complete(const BeakOk('stale'));
    await first;
    expect(viewModel.data.value, 'fresh');
    expect(viewModel.isLoading.value, isFalse);
  });

  test('reload runs the last read again; replace mirrors a write', () async {
    final viewModel = BeakReadViewModel<int>(0);
    addTearDown(viewModel.dispose);
    await viewModel.reload();
    expect(viewModel.hasData.value, isFalse);

    var reads = 0;
    await viewModel.load(() async => BeakOk(++reads));
    await viewModel.reload();
    expect((reads, viewModel.data.value), (2, 2));

    viewModel.replace(10);
    expect((viewModel.data.value, viewModel.hasData.value), (10, true));
  });

  test('an answer arriving after dispose is dropped', () async {
    final viewModel = BeakReadViewModel<int>(0);
    final pending = Completer<BeakResult<int>>();
    final load = viewModel.load(() => pending.future);
    viewModel.dispose();
    pending.complete(const BeakOk(1));
    await expectLater(load, completes);
  });
}
