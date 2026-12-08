/// Graph commits on one adapter are serialized in the process only when the
/// adapter needs it: an adapter whose transactions share one connection or
/// one in-memory store would interleave them, a pooled one isolates them.
library;

import 'dart:async';

import 'package:beak_backend/beak_backend.dart';
import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';
import 'package:worm/worm.dart';

import '../../support/api_models.dart';

BeakSavePlan _note(String saveId) => BeakSavePlan(
  saveId: saveId,
  root: BeakRecordRef.draft('notes', saveId),
  operations: [
    BeakSaveOperation(
      id: saveId,
      kind: BeakSaveOperationKind.create,
      target: BeakRecordRef.draft('notes', saveId),
      values: BeakRecord.fromRow({'title': 'Note $saveId'}),
    ),
  ],
);

Future<InMemoryAdapter> _database({required bool concurrent}) async {
  final adapter = InMemoryAdapter(
    capabilities: InMemoryAdapter().capabilities.copyWith(
      supportsConcurrentTransactions: concurrent,
    ),
  );
  await adapter.connect();
  for (final descriptor in apiSchema) {
    await adapter.executeSchema(descriptor);
  }
  await const BeakCommitReceiptsMigration().up(adapter);
  return adapter;
}

void main() {
  tearDown(Worm.reset);

  test('an adapter that isolates concurrent transactions runs two saves '
      'at the same time', () async {
    final adapter = await _database(concurrent: true);
    final secondStarted = Completer<void>();
    final service = BeakGraphCommitService(
      registry: createApiRegistry(),
      source: WormDataSource(createApiRegistry(), adapter: adapter),
      preparePlan: (plan, transaction, principal) async {
        if (plan.saveId == 'first') {
          // Finishes only once the second save is inside its own
          // transaction: serialized saves would wait on each other forever.
          await secondStarted.future;
        } else {
          secondStarted.complete();
        }
        return plan;
      },
    );

    final results = await Future.wait([
      service.commit(_note('first')),
      service.commit(_note('second')),
    ]).timeout(const Duration(seconds: 5));

    expect(results.every((result) => result.complete), isTrue);
    expect(
      await adapter.select(const QueryDescriptor(table: 'notes')),
      hasLength(2),
    );
  });

  test('an adapter that does not isolate them runs one save after the '
      'other', () async {
    final adapter = await _database(concurrent: false);
    final events = <String>[];
    final service = BeakGraphCommitService(
      registry: createApiRegistry(),
      source: WormDataSource(createApiRegistry(), adapter: adapter),
      preparePlan: (plan, transaction, principal) async {
        events.add('${plan.saveId} starts');
        await Future<void>.delayed(const Duration(milliseconds: 20));
        events.add('${plan.saveId} ends');
        return plan;
      },
    );

    await Future.wait([
      service.commit(_note('first')),
      service.commit(_note('second')),
    ]);

    expect(events, [
      'first starts',
      'first ends',
      'second starts',
      'second ends',
    ]);
  });
}
