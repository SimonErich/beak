/// Beak's own receipt table records when each receipt was stored, so a host
/// can age receipts out without owning the table.
library;

import 'package:beak_backend/beak_backend.dart';
import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';
import 'package:worm/worm.dart';
import 'package:worm_sqlite/worm_sqlite.dart';

import '../../support/api_models.dart';

BeakSavePlan _note(String saveId) => BeakSavePlan(
  saveId: saveId,
  root: const BeakRecordRef.draft('notes', 'note'),
  operations: [
    BeakSaveOperation(
      id: 'note',
      kind: BeakSaveOperationKind.create,
      target: const BeakRecordRef.draft('notes', 'note'),
      values: BeakRecord.fromRow({'title': 'A note'}),
    ),
  ],
);

const QueryDescriptor _receipts = QueryDescriptor(
  table: BeakCommitReceiptsMigration.table,
);

void main() {
  tearDown(Worm.reset);

  group('BeakCommitReceiptsCreatedAtMigration', () {
    test('runs after the migration that creates the table', () {
      const migration = BeakCommitReceiptsCreatedAtMigration();

      expect(migration.dependsOn, [const BeakCommitReceiptsMigration().name]);
      expect(
        migration.name.compareTo(const BeakCommitReceiptsMigration().name),
        greaterThan(0),
      );
    });

    test('stamps the receipts already stored with the time it runs', () async {
      final adapter = await createApiTestDatabase();
      await const BeakCommitReceiptsMigration().up(adapter);
      await adapter.insert(
        const InsertDescriptor(
          table: BeakCommitReceiptsMigration.table,
          values: {
            'id': 'older',
            'request_hash': 'h',
            'request_json': '{}',
            'result_json': '{}',
          },
        ),
      );
      final before = DateTime.now();

      await const BeakCommitReceiptsCreatedAtMigration().up(adapter);

      final stamped = (await adapter.select(_receipts)).single['created_at'];
      expect(stamped, isA<DateTime>());
      if (stamped is! DateTime) return;
      expect(stamped.isBefore(before), isFalse);
      expect(stamped.isAfter(DateTime.now()), isFalse);
    });

    test('adds the column on SQLite and takes it away again', () async {
      final adapter = SqliteAdapter.memory();
      await adapter.connect();
      addTearDown(adapter.disconnect);
      await const BeakCommitReceiptsMigration().up(adapter);
      await adapter.insert(
        const InsertDescriptor(
          table: BeakCommitReceiptsMigration.table,
          values: {
            'id': 'older',
            'request_hash': 'h',
            'request_json': '{}',
            'result_json': '{}',
          },
        ),
      );

      await const BeakCommitReceiptsCreatedAtMigration().up(adapter);
      expect((await adapter.select(_receipts)).single['created_at'], isNotNull);

      await const BeakCommitReceiptsCreatedAtMigration().down(adapter);
      expect(
        (await adapter.select(_receipts)).single.containsKey('created_at'),
        isFalse,
      );
    });

    test('like the migration creating the table, running it twice is '
        'harmless', () async {
      final adapter = SqliteAdapter.memory();
      await adapter.connect();
      addTearDown(adapter.disconnect);
      await const BeakCommitReceiptsMigration().up(adapter);
      await const BeakCommitReceiptsCreatedAtMigration().up(adapter);

      await const BeakCommitReceiptsMigration().up(adapter);
      await const BeakCommitReceiptsCreatedAtMigration().up(adapter);

      expect(
        (await adapter.introspectSchema())[BeakCommitReceiptsMigration.table],
        contains('created_at'),
      );
    });
  });

  group('Beak\'s own receipt table', () {
    late InMemoryAdapter adapter;
    final DateTime now = DateTime.utc(2026, 12, 5, 9);

    BeakGraphCommitService service({DateTime? at}) => BeakGraphCommitService(
      registry: createApiRegistry(),
      source: WormDataSource(createApiRegistry(), adapter: adapter),
      now: () => at ?? now,
    );

    setUp(() async {
      Worm.seedRandom(42);
      adapter = await createApiTestDatabase();
      await const BeakCommitReceiptsMigration().up(adapter);
      await const BeakCommitReceiptsCreatedAtMigration().up(adapter);
    });

    test('names its creation timestamp', () {
      expect(BeakCommitReceiptTable.beak.createdAtColumn, 'created_at');
      expect(BeakCommitReceiptTable.beak.columns, contains('created_at'));
    });

    test('a receipt records the time it was first stored', () async {
      await service().commit(_note('save-1'));

      final row = (await adapter.select(_receipts)).single;
      expect(row['created_at'], now);
    });

    test('pruning by age removes old receipts and keeps recent ones', () async {
      await service(
        at: now.subtract(const Duration(days: 90)),
      ).commit(_note('old'));
      await service(
        at: now.subtract(const Duration(days: 1)),
      ).commit(_note('recent'));

      final removed = await BeakCommitReceiptTable.beak.prune(
        adapter,
        olderThan: const Duration(days: 30),
        now: () => now,
      );

      expect(removed, 1);
      await expectLater(
        service().recover('old'),
        throwsA(isA<BeakNotFoundException>()),
      );
      expect((await service().recover('recent')).complete, isTrue);
    });

    test('the service prunes the same table with its own clock', () async {
      await service(
        at: now.subtract(const Duration(days: 90)),
      ).commit(_note('old'));

      expect(
        await service().pruneReceipts(olderThan: const Duration(days: 30)),
        1,
      );
      expect(await adapter.select(_receipts), isEmpty);
    });

    test('a negative age is refused', () async {
      await expectLater(
        BeakCommitReceiptTable.beak.prune(
          adapter,
          olderThan: const Duration(days: -1),
        ),
        throwsA(isA<BeakConfigurationException>()),
      );
    });

    test('a mapping without a timestamp cannot be pruned by age', () async {
      const untimed = BeakCommitReceiptTable(
        table: BeakCommitReceiptsMigration.table,
        keyColumn: 'id',
        requestHashColumn: 'request_hash',
        requestJsonColumn: 'request_json',
        resultJsonColumn: 'result_json',
      );

      await expectLater(
        untimed.prune(adapter, olderThan: const Duration(days: 30)),
        throwsA(
          isA<BeakConfigurationException>().having(
            (error) => error.message,
            'message',
            contains('createdAtColumn'),
          ),
        ),
      );
    });
  });

  test('the receipts of a SQLite database age out after both migrations '
      'ran', () async {
    final adapter = SqliteAdapter.memory();
    await adapter.connect();
    addTearDown(adapter.disconnect);
    for (final descriptor in apiSchema) {
      await adapter.executeSchema(descriptor);
    }
    await const BeakCommitReceiptsMigration().up(adapter);
    await const BeakCommitReceiptsCreatedAtMigration().up(adapter);
    final now = DateTime.utc(2026, 12, 5, 9);
    final source = WormDataSource(createApiRegistry(), adapter: adapter);
    await BeakGraphCommitService(
      registry: createApiRegistry(),
      source: source,
      now: () => now.subtract(const Duration(days: 90)),
    ).commit(_note('old'));
    await BeakGraphCommitService(
      registry: createApiRegistry(),
      source: source,
      now: () => now,
    ).commit(_note('recent'));

    final removed = await BeakCommitReceiptTable.beak.prune(
      adapter,
      olderThan: const Duration(days: 30),
      now: () => now,
    );

    expect(removed, 1);
    expect(await adapter.select(_receipts), hasLength(1));
  });
}
