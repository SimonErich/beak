/// A failure inside a graph commit is answered with a receipt, a `200`, so
/// the error-mapping middleware never sees it. The commit service reports the
/// ones an operator must hear about to the unexpected-error listener itself.
library;

import 'dart:convert';

import 'package:beak_backend/beak_backend.dart';
import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';
import 'package:worm/worm.dart';

import '../../support/api_models.dart';

BeakSavePlan _note(String saveId, {Object title = 'A note'}) => BeakSavePlan(
  saveId: saveId,
  root: const BeakRecordRef.draft('notes', 'note'),
  operations: [
    BeakSaveOperation(
      id: 'note',
      kind: BeakSaveOperationKind.create,
      target: const BeakRecordRef.draft('notes', 'note'),
      values: BeakRecord.fromRow({'title': title}),
    ),
  ],
);

void main() {
  late InMemoryAdapter adapter;
  late WormDataSource source;
  late List<Object> reported;

  setUp(() async {
    Worm.seedRandom(42);
    adapter = await createApiTestDatabase();
    await const BeakCommitReceiptsMigration().up(adapter);
    source = WormDataSource(createApiRegistry(), adapter: adapter);
    reported = [];
  });
  tearDown(Worm.reset);

  BeakGraphCommitService service({BeakSaveOperationExecutor? executor}) =>
      BeakGraphCommitService(
        registry: createApiRegistry(),
        source: source,
        executeOperation: executor,
        onUnexpectedError: (error, _) => reported.add(error),
      );

  test('an untyped failure of an operation reaches the listener', () async {
    final result = await service(
      executor: (_) async => throw StateError('use case broke'),
    ).commit(_note('save-1'));

    expect(result.complete, isFalse);
    expect(reported, [
      isA<StateError>().having(
        (error) => error.message,
        'message',
        'use case broke',
      ),
    ]);
  });

  test('a broken invariant of a domain write reaches the listener', () async {
    final result = await service(
      executor: (_) async => const BeakSaveOperationWrite(),
    ).commit(_note('save-1'));

    expect(result.complete, isFalse);
    expect(reported, [isA<BeakInternalException>()]);
  });

  test('a refusal is the caller\'s answer and is not reported', () async {
    final result = await service().commit(_note('save-1', title: ''));

    expect(result.complete, isFalse);
    expect(result.outcomes.single.error?.code, BeakErrorCode.validation);
    expect(reported, isEmpty);
  });

  test('a host exception the finalizer throws as a configuration error '
      'reaches the listener', () async {
    final failing = BeakGraphCommitService(
      registry: createApiRegistry(),
      source: source,
      finalizePlan: (_, _, _, _) async =>
          throw const BeakConfigurationException('No mail transport.'),
      onUnexpectedError: (error, _) => reported.add(error),
    );

    final result = await failing.commit(_note('save-1'));

    expect(result.complete, isFalse);
    expect(reported, [isA<BeakConfigurationException>()]);
  });

  test('beakApiRouter hands its listener to the commit service', () async {
    final handler = beakApiRouter(
      registry: createApiRegistry(),
      dataSource: source,
      executeOperation: (_) async => throw StateError('use case broke'),
      onUnexpectedError: (error, _) => reported.add(error),
    );

    final response = await handler(
      Request(
        'POST',
        Uri.parse('http://localhost/api/commits'),
        body: jsonEncode(_note('save-1').toJson()),
      ),
    );

    expect(response.statusCode, 200);
    expect(reported, [isA<StateError>()]);
  });
}
