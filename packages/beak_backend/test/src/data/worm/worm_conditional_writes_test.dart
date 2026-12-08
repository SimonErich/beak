import 'package:beak_backend/beak_backend.dart';
import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';
import 'package:worm/worm.dart';

/// `WormDataSource` keeps version preconditions itself: a write applies only
/// while the stored update timestamp is the one the caller read.
final class _Note extends BeakModel {
  const _Note();

  @override
  String get table => 'notes';

  @override
  String get displayColumnKey => 'title';

  @override
  bool get softDeletes => true;

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
    BeakStringColumn(key: 'title', label: 'Title'),
    BeakDateTimeColumn(key: 'updated_at', label: 'Updated'),
    BeakDateTimeColumn(key: 'deleted_at', label: 'Deleted'),
  ];
}

final class _Tag extends BeakModel {
  const _Tag();

  @override
  String get table => 'tags';

  @override
  String get displayColumnKey => 'name';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
    BeakStringColumn(key: 'name', label: 'Name'),
  ];
}

void main() {
  final loaded = DateTime.utc(2026, 12, 5, 9);
  final later = DateTime.utc(2026, 12, 5, 10);
  late InMemoryAdapter adapter;
  late BeakConditionalWriteDataSource source;
  late WormDataSource worm;

  setUp(() async {
    adapter = InMemoryAdapter();
    await adapter.connect();
    for (final schema in const [
      SchemaDescriptor.createTable(
        table: 'notes',
        columns: [
          SchemaColumn(name: 'id', type: ColumnType.text, isPrimaryKey: true),
          SchemaColumn(name: 'title', type: ColumnType.text),
          SchemaColumn(name: 'updated_at', type: ColumnType.dateTime),
          SchemaColumn(
            name: 'deleted_at',
            type: ColumnType.dateTime,
            nullable: true,
          ),
        ],
      ),
      SchemaDescriptor.createTable(
        table: 'tags',
        columns: [
          SchemaColumn(name: 'id', type: ColumnType.text, isPrimaryKey: true),
          SchemaColumn(name: 'name', type: ColumnType.text),
        ],
      ),
    ]) {
      await adapter.executeSchema(schema);
    }
    await adapter.insert(
      InsertDescriptor(
        table: 'notes',
        values: {'id': 'n1', 'title': 'Draft', 'updated_at': loaded},
      ),
    );
    await adapter.insert(
      const InsertDescriptor(table: 'tags', values: {'id': 't1', 'name': 'A'}),
    );
    worm = WormDataSource(
      BeakModelRegistry()
        ..register(const _Note())
        ..register(const _Tag()),
      adapter: adapter,
      now: () => later,
    );
    source = worm;
  });
  tearDown(Worm.reset);

  DateTime? revision(BeakRecord? record) => switch (record?['updated_at']) {
    BeakDateTimeValue(:final value) => value,
    _ => null,
  };

  test('an update against the current revision applies and stamps a new '
      'one', () async {
    final updated = await source.updateIfUnchanged(
      'notes',
      'n1',
      BeakRecord.fromRow({'title': 'Edited'}),
      expectedUpdatedAt: loaded,
    );

    expect(updated['title']?.raw, 'Edited');
    expect(revision(updated), later);
  });

  test('an update that changes nothing keeps the stored revision', () async {
    final updated = await source.updateIfUnchanged(
      'notes',
      'n1',
      BeakRecord.fromRow({'title': 'Draft'}),
      expectedUpdatedAt: loaded,
    );

    expect(revision(updated), loaded);
  });

  test('a stale revision is a conflict and writes nothing', () async {
    await expectLater(
      source.updateIfUnchanged(
        'notes',
        'n1',
        BeakRecord.fromRow({'title': 'Edited'}),
        expectedUpdatedAt: loaded.subtract(const Duration(minutes: 1)),
      ),
      throwsA(isA<BeakConflictException>()),
    );
    await expectLater(
      source.deleteIfUnchanged(
        'notes',
        'n1',
        expectedUpdatedAt: loaded.subtract(const Duration(minutes: 1)),
      ),
      throwsA(isA<BeakConflictException>()),
    );

    expect((await worm.getOne('notes', 'n1'))?['title']?.raw, 'Draft');
  });

  test('a delete against the current revision moves a soft-deleting record '
      'to the trash', () async {
    await source.deleteIfUnchanged('notes', 'n1', expectedUpdatedAt: loaded);

    expect(await worm.getOne('notes', 'n1'), isNull);
    final rows = await adapter.select(const QueryDescriptor(table: 'notes'));
    expect(rows.single['deleted_at'], later);
  });

  test('a model without an update timestamp cannot take a precondition', () {
    expect(
      source.deleteIfUnchanged('tags', 't1', expectedUpdatedAt: loaded),
      throwsA(isA<BeakValidationException>()),
    );
  });
}
