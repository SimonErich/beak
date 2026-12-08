import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';

/// Keeps one revision per record and refuses a write against another one.
final class _RevisionedStore implements BeakConditionalWriteDataSource {
  final Map<Object, DateTime> revisions = {};
  final Map<Object, BeakRecord> records = {};

  void _requireRevision(Object id, DateTime expectedUpdatedAt) {
    if (revisions[id] != expectedUpdatedAt) {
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
    _requireRevision(id, expectedUpdatedAt);
    revisions[id] = expectedUpdatedAt.add(const Duration(milliseconds: 1));
    return records[id] = BeakRecord(
      values: {...?records[id]?.values, ...values.values},
    );
  }

  @override
  Future<void> deleteIfUnchanged(
    String table,
    Object id, {
    required DateTime expectedUpdatedAt,
  }) async {
    _requireRevision(id, expectedUpdatedAt);
    revisions.remove(id);
    records.remove(id);
  }
}

void main() {
  final DateTime loaded = DateTime.utc(2026, 12, 5);

  test('a write against the revision it read applies', () async {
    final store = _RevisionedStore()..revisions['n1'] = loaded;
    final BeakConditionalWriteDataSource source = store;

    final updated = await source.updateIfUnchanged(
      'notes',
      'n1',
      BeakRecord.fromRow({'title': 'Edited'}),
      expectedUpdatedAt: loaded,
    );

    expect(updated['title']?.raw, 'Edited');
    await expectLater(
      source.deleteIfUnchanged('notes', 'n1', expectedUpdatedAt: loaded),
      throwsA(isA<BeakConflictException>()),
      reason: 'the update moved the revision on',
    );
  });

  test('a write against a stale revision is a conflict', () async {
    final BeakConditionalWriteDataSource source = _RevisionedStore()
      ..revisions['n1'] = loaded.add(const Duration(seconds: 1));

    await expectLater(
      source.updateIfUnchanged(
        'notes',
        'n1',
        const BeakRecord(values: {}),
        expectedUpdatedAt: loaded,
      ),
      throwsA(isA<BeakConflictException>()),
    );
  });
}
