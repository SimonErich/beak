/// A version precondition (`expectedUpdatedAt`) needs a source that can check
/// it and write in one step. Any source that implements
/// [BeakConditionalWriteDataSource] gets it, not only a worm one; a source
/// that does not is refused the operation before anything is written.
library;

import 'package:beak_backend/beak_backend.dart';
import 'package:beak_core/beak_core.dart';
import 'package:beak_test/beak_test.dart';
import 'package:test/test.dart';

final class _Doc extends BeakModel {
  const _Doc();

  @override
  String get table => 'docs';

  @override
  String get displayColumnKey => 'title';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
    BeakStringColumn(key: 'title', label: 'Title'),
    BeakDateTimeColumn(key: 'updated_at', label: 'Updated'),
  ];
}

/// An in-memory source that also keeps version preconditions.
final class _RevisionedSource
    implements BeakDataSource, BeakConditionalWriteDataSource {
  _RevisionedSource(this.inner);

  final InMemoryBeakDataSource inner;
  final List<String> conditionalWrites = [];

  Future<void> _require(String table, Object id, DateTime expected) async {
    final stored = switch ((await inner.getOne(table, id))?['updated_at']) {
      BeakDateTimeValue(:final value) => value,
      _ => null,
    };
    if (stored == null || !stored.isAtSameMomentAs(expected)) {
      throw const BeakConflictException(
        'The record changed since it was loaded.',
      );
    }
  }

  @override
  Future<BeakRecord> updateIfUnchanged(
    String table,
    Object id,
    BeakRecord values, {
    required DateTime expectedUpdatedAt,
  }) async {
    await _require(table, id, expectedUpdatedAt);
    conditionalWrites.add('update $id');
    return inner.update(table, id, values);
  }

  @override
  Future<void> deleteIfUnchanged(
    String table,
    Object id, {
    required DateTime expectedUpdatedAt,
  }) async {
    await _require(table, id, expectedUpdatedAt);
    conditionalWrites.add('delete $id');
    await inner.delete(table, id);
  }

  @override
  Future<BeakPage<BeakRecord>> query(BeakQuerySpec spec) => inner.query(spec);

  @override
  Future<BeakRecord?> getOne(String table, Object id) =>
      inner.getOne(table, id);

  @override
  Future<BeakRecord> create(String table, BeakRecord data) =>
      inner.create(table, data);

  @override
  Future<BeakRecord> update(String table, Object id, BeakRecord data) =>
      inner.update(table, id, data);

  @override
  Future<void> delete(String table, Object id, {bool force = false}) =>
      inner.delete(table, id, force: force);

  @override
  Future<BeakRecord> restore(String table, Object id) =>
      inner.restore(table, id);

  @override
  Future<List<BeakRecord>> batchGet(String table, List<Object> ids) =>
      inner.batchGet(table, ids);

  @override
  Future<void> attach(
    String table,
    Object id,
    String relationKey,
    List<Object> relatedIds,
  ) => inner.attach(table, id, relationKey, relatedIds);

  @override
  Future<void> detach(
    String table,
    Object id,
    String relationKey,
    List<Object> relatedIds,
  ) => inner.detach(table, id, relationKey, relatedIds);

  @override
  Future<num> aggregate(BeakAggregateSpec spec) => inner.aggregate(spec);
}

final DateTime _loaded = DateTime.utc(2026, 12, 5, 9);

BeakSavePlan _rename(String saveId, {required DateTime expected}) =>
    BeakSavePlan(
      saveId: saveId,
      root: const BeakRecordRef.existing('docs', 'd1'),
      operations: [
        BeakSaveOperation(
          id: 'doc',
          kind: BeakSaveOperationKind.update,
          target: const BeakRecordRef.existing('docs', 'd1'),
          values: BeakRecord.fromRow({'title': 'Renamed'}),
          expectedUpdatedAt: expected,
        ),
      ],
    );

void main() {
  late BeakModelRegistry registry;
  late InMemoryBeakDataSource memory;

  setUp(() {
    registry = BeakModelRegistry()..register(const _Doc());
    memory = InMemoryBeakDataSource(registry: registry)
      ..seed(const _Doc(), [
        BeakRecord(
          values: {
            'id': const BeakStringValue('d1'),
            'title': const BeakStringValue('Draft'),
            'updated_at': BeakDateTimeValue(_loaded),
          },
        ),
      ]);
  });

  test('a source without the capability refuses the precondition before '
      'writing', () async {
    final service = BeakGraphCommitService(registry: registry, source: memory);

    final result = await service.commit(_rename('save-1', expected: _loaded));

    expect(service.commitCapabilities.conditionalWrites, isFalse);
    expect(result.outcomes.single.status, BeakWriteOutcome.unapplied);
    expect(
      result.outcomes.single.error?.message,
      'This provider does not support conditional graph writes.',
    );
    expect(memory.rowsOf('docs').single['title']?.raw, 'Draft');
  });

  test('a source with the capability says so', () {
    final service = BeakGraphCommitService(
      registry: registry,
      source: _RevisionedSource(memory),
    );

    expect(service.commitCapabilities.conditionalWrites, isTrue);
    expect(service.commitCapabilities.atomicGraph, isFalse);
  });

  test('a source with the capability applies a current precondition '
      'through it', () async {
    final source = _RevisionedSource(memory);
    final service = BeakGraphCommitService(registry: registry, source: source);

    final result = await service.commit(_rename('save-1', expected: _loaded));

    expect(result.complete, isTrue);
    expect(source.conditionalWrites, ['update d1']);
    expect(memory.rowsOf('docs').single['title']?.raw, 'Renamed');
  });

  test('a source with the capability refuses a stale precondition as a '
      'conflict', () async {
    final source = _RevisionedSource(memory);
    final service = BeakGraphCommitService(registry: registry, source: source);

    final result = await service.commit(
      _rename('save-1', expected: _loaded.subtract(const Duration(hours: 1))),
    );

    expect(result.outcomes.single.status, BeakWriteOutcome.unapplied);
    expect(result.outcomes.single.error?.code, BeakErrorCode.conflict);
    expect(memory.rowsOf('docs').single['title']?.raw, 'Draft');
  });
}
