import 'dart:async';

import 'package:beak_core/beak_core.dart';
import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/panel_fixtures.dart';

final class _Source extends FakeDataSource implements BeakMutationSource {
  final StreamController<BeakDataChange> _changes =
      StreamController.broadcast();

  @override
  Stream<BeakDataChange> get changes => _changes.stream;

  void wrote(String table) => _changes.add(BeakDataChange({table}));
}

/// Reads through [read] keyed on [term] and prints the state it is in.
final class _Reader extends HookWidget {
  const _Reader({required this.read, required this.term, this.source});

  final Future<BeakResult<String>> Function(String term) read;
  final String term;
  final BeakDataSource? source;

  @override
  Widget build(BuildContext context) {
    final state = useBeakRead(
      () => read(term),
      initial: 'none',
      keys: [term],
      source: source,
      table: 'items',
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          Text('data:${state.data}'),
          Text('loading:${state.isLoading}'),
          Text('loaded:${state.hasData}'),
          if (state.failure case final BeakException failure)
            GestureDetector(
              onTap: state.retry,
              child: Text('failed:${failure.message}'),
            ),
          GestureDetector(
            onTap: () => state.replace('written'),
            child: const Text('mirror'),
          ),
        ],
      ),
    );
  }
}

void main() {
  testWidgets('shows the initial value, then the answer', (tester) async {
    final answer = Completer<BeakResult<String>>();
    await tester.pumpWidget(_Reader(read: (_) => answer.future, term: 'a'));
    expect(find.text('data:none'), findsOneWidget);
    expect(find.text('loading:true'), findsOneWidget);
    expect(find.text('loaded:false'), findsOneWidget);

    answer.complete(const BeakOk('first'));
    await tester.pumpAndSettle();
    expect(find.text('data:first'), findsOneWidget);
    expect(find.text('loading:false'), findsOneWidget);
    expect(find.text('loaded:true'), findsOneWidget);
  });

  testWidgets('reads again when its keys change, not on every rebuild', (
    tester,
  ) async {
    final terms = <String>[];
    Future<BeakResult<String>> read(String term) async {
      terms.add(term);
      return BeakOk(term);
    }

    await tester.pumpWidget(_Reader(read: read, term: 'a'));
    await tester.pumpWidget(_Reader(read: read, term: 'a'));
    await tester.pumpAndSettle();
    expect(terms, ['a']);

    await tester.pumpWidget(_Reader(read: read, term: 'b'));
    await tester.pumpAndSettle();
    expect(terms, ['a', 'b']);
    expect(find.text('data:b'), findsOneWidget);
  });

  testWidgets('reads again after a confirmed write to its table', (
    tester,
  ) async {
    final source = _Source();
    var reads = 0;
    await tester.pumpWidget(
      _Reader(
        read: (_) async => BeakOk('read ${++reads}'),
        term: 'a',
        source: source,
      ),
    );
    await tester.pumpAndSettle();
    source.wrote('other');
    await tester.pumpAndSettle();
    expect(find.text('data:read 1'), findsOneWidget);

    source.wrote('items');
    await tester.pumpAndSettle();
    expect(find.text('data:read 2'), findsOneWidget);
  });

  testWidgets('a failure keeps the data, and retry reads again', (
    tester,
  ) async {
    var fail = false;
    var reads = 0;
    Future<BeakResult<String>> read(String _) async {
      reads++;
      return fail
          ? const BeakErr(BeakTransportException('offline'))
          : BeakOk('read $reads');
    }

    await tester.pumpWidget(_Reader(read: read, term: 'a'));
    await tester.pumpAndSettle();
    fail = true;
    await tester.pumpWidget(_Reader(read: read, term: 'b'));
    await tester.pumpAndSettle();
    expect(find.text('data:read 1'), findsOneWidget);
    expect(find.text('failed:offline'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('failed:offline'));
    await tester.pumpAndSettle();
    expect(find.text('data:read 3'), findsOneWidget);
    expect(find.textContaining('failed:'), findsNothing);
  });

  testWidgets('replace shows a written value before the next read', (
    tester,
  ) async {
    await tester.pumpWidget(
      _Reader(read: (_) async => const BeakOk('read'), term: 'a'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('mirror'));
    await tester.pumpAndSettle();
    expect(find.text('data:written'), findsOneWidget);
  });

  testWidgets('an answer after unmount is dropped quietly', (tester) async {
    final answer = Completer<BeakResult<String>>();
    await tester.pumpWidget(_Reader(read: (_) => answer.future, term: 'a'));
    await tester.pumpWidget(const SizedBox());
    answer.complete(const BeakOk('late'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
