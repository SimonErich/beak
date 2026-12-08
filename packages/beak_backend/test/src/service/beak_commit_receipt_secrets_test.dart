/// A receipt keeps the plan and the stored records of a save, and keeps them
/// for as long as the receipt lives. A password value is in neither: the
/// receipt is stored without it, while the request hash still covers it, so a
/// replay with the same password is a replay and one with another password is
/// a different request.
library;

import 'package:beak_backend/beak_backend.dart';
import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';
import 'package:worm/worm.dart';

const String _secret = 'correct-horse-battery-staple';

final class _Account extends BeakModel {
  const _Account();

  @override
  String get table => 'accounts';

  @override
  String get displayColumnKey => 'name';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
    BeakStringColumn(key: 'name', label: 'Name', rules: [BeakRequired()]),
    BeakStringColumn(
      key: 'secret',
      label: 'Secret',
      semantic: BeakSemantic.password(),
    ),
  ];
}

/// An adapter without transactions over the in-memory one: a save through it
/// is staged, its receipt checkpointed in the database after every write.
final class _PlainAdapter extends DatabaseAdapter {
  _PlainAdapter(this.inner);

  final DatabaseAdapter inner;

  @override
  Future<Map<String, Object?>?> selectOne(QueryDescriptor query) =>
      inner.selectOne(query);

  @override
  Future<List<Map<String, Object?>>> select(QueryDescriptor query) =>
      inner.select(query);

  @override
  Future<int> update(UpdateDescriptor update) => inner.update(update);

  @override
  Future<Map<String, Object?>> insert(InsertDescriptor insert) =>
      inner.insert(insert);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

BeakModelRegistry _registry() =>
    BeakModelRegistry()..register(const _Account());

BeakSavePlan _signUp(
  String saveId, {
  String secret = _secret,
  bool withInvalidSecond = false,
}) => BeakSavePlan(
  saveId: saveId,
  root: const BeakRecordRef.draft('accounts', 'ann'),
  operations: [
    BeakSaveOperation(
      id: 'ann',
      kind: BeakSaveOperationKind.create,
      target: const BeakRecordRef.draft('accounts', 'ann'),
      values: BeakRecord.fromRow({'id': 'a', 'name': 'Ann', 'secret': secret}),
    ),
    if (withInvalidSecond)
      BeakSaveOperation(
        id: 'nameless',
        kind: BeakSaveOperationKind.create,
        target: const BeakRecordRef.draft('accounts', 'nameless'),
        values: BeakRecord.fromRow({'id': 'b', 'secret': secret}),
      ),
  ],
);

Future<String> _storedReceipts(DatabaseAdapter adapter) async => [
  for (final row in await adapter.select(
    const QueryDescriptor(table: BeakCommitReceiptsMigration.table),
  ))
    row.values.join('|'),
].join('\n');

void main() {
  late InMemoryAdapter adapter;

  setUp(() async {
    Worm.seedRandom(42);
    adapter = InMemoryAdapter();
    await adapter.connect();
    await adapter.executeSchema(
      const SchemaDescriptor.createTable(
        table: 'accounts',
        columns: [
          SchemaColumn(name: 'id', type: ColumnType.text, isPrimaryKey: true),
          SchemaColumn(name: 'name', type: ColumnType.text, nullable: true),
          SchemaColumn(name: 'secret', type: ColumnType.text, nullable: true),
        ],
      ),
    );
    await const BeakCommitReceiptsMigration().up(adapter);
  });
  tearDown(Worm.reset);

  BeakGraphCommitService service(DatabaseAdapter over) =>
      BeakGraphCommitService(
        registry: _registry(),
        source: WormDataSource(_registry(), adapter: over),
      );

  test('an atomic receipt stores neither the submitted nor the '
      'stored password', () async {
    final result = await service(adapter).commit(_signUp('save-1'));

    expect(result.complete, isTrue);
    final stored = await _storedReceipts(adapter);
    expect(stored, contains('"saveId":"save-1"'));
    expect(stored, contains('Ann'));
    expect(stored, isNot(contains(_secret)));
  });

  test('the account itself still holds the password', () async {
    await service(adapter).commit(_signUp('save-1'));

    final rows = await adapter.select(const QueryDescriptor(table: 'accounts'));
    expect(rows.single['secret'], _secret);
  });

  test('a rejected receipt stores no password', () async {
    final result = await service(
      adapter,
    ).commit(_signUp('save-1', withInvalidSecond: true));

    expect(result.complete, isFalse);
    expect(await _storedReceipts(adapter), isNot(contains(_secret)));
  });

  test('a staged receipt stores no password in any checkpoint', () async {
    final staged = service(_PlainAdapter(adapter));

    final result = await staged.commit(_signUp('save-1'));

    expect(result.mode, BeakSaveMode.staged);
    expect(result.complete, isTrue);
    expect(await _storedReceipts(adapter), isNot(contains(_secret)));
  });

  test('the request hash still covers the password', () async {
    final first = await service(adapter).commit(_signUp('save-1'));

    final replay = await service(adapter).commit(_signUp('save-1'));
    expect(replay.toJson(), first.toJson());
    await expectLater(
      service(adapter).commit(_signUp('save-1', secret: 'another one')),
      throwsA(isA<BeakConflictException>()),
    );
  });

  test('recovering the save reads the stored receipt', () async {
    final first = await service(adapter).commit(_signUp('save-1'));

    final recovered = await service(adapter).recover('save-1');

    expect(recovered.toJson(), first.toJson());
    expect(recovered.outcomes.single.record?['secret'], isNull);
  });
}
