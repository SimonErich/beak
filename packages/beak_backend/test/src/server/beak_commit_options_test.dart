import 'dart:convert';

import 'package:beak_backend/beak_backend.dart';
import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';
import 'package:worm/worm.dart';

import '../../support/api_models.dart';

enum _Write { note }

final class _AdmittingNotes extends BeakModel {
  const _AdmittingNotes();

  @override
  String get table => 'notes';

  @override
  String get displayColumnKey => 'title';

  @override
  List<BeakColumn> get columns => const NoteModel().columns;

  @override
  BeakAdmission get admission =>
      const BeakAdmission(writable: [NoteColumns.title], write: _Write.note);
}

BeakWriteBindings<_Write> _stampingWrites() => BeakWriteBindings<_Write>(
  (binding) => BeakWriteHandler.derive(
    (context) => BeakRecord.fromRow({'body': 'stamped by the binding'}),
  ),
);

final class _GhostLoadNotes extends BeakModel {
  const _GhostLoadNotes();

  @override
  String get table => 'notes';

  @override
  String get displayColumnKey => 'title';

  @override
  List<BeakColumn> get columns => const NoteModel().columns;

  @override
  List<BeakRecordRule> get validationRules => const [_GhostRule()];
}

final class _GhostRule extends BeakRecordRule {
  const _GhostRule();

  @override
  List<BeakFieldRef<Object>> get fields => const [];

  @override
  Map<String, List<String>> validate(BeakRecord record) => const {};

  @override
  List<BeakRelationLoad> get relationLoads => const [BeakRelationLoad('ghost')];
}

void main() {
  late InMemoryAdapter adapter;
  late BeakModelRegistry registry;
  late WormDataSource source;

  setUp(() async {
    Worm.seedRandom(42);
    adapter = await createApiTestDatabase();
    await const BeakCommitReceiptsMigration().up(adapter);
    registry = BeakModelRegistry()
      ..register(const _AdmittingNotes())
      ..register(const LabelModel())
      ..register(const CommentModel());
    source = WormDataSource(registry, adapter: adapter);
  });

  tearDown(Worm.reset);

  Future<Response> send(
    Handler handler,
    String method,
    String path, [
    Object? body,
  ]) async => handler(
    Request(
      method,
      Uri.parse('http://localhost$path'),
      body: body == null ? null : jsonEncode(body),
    ),
  );

  Future<Response> commit(Handler handler) => send(
    handler,
    'POST',
    '/api/commits',
    BeakSavePlan(
      saveId: 'save-1',
      root: const BeakRecordRef.draft('notes', 'draft'),
      operations: [
        BeakSaveOperation(
          id: 'create',
          kind: BeakSaveOperationKind.create,
          target: const BeakRecordRef.draft('notes', 'draft'),
          values: BeakRecord.fromRow({'title': 'Saved'}),
        ),
      ],
    ).toJson(),
  );

  Handler pipeline(Handler api) => const Pipeline()
      .addMiddleware(beakJsonMiddleware())
      .addMiddleware(beakErrorMappingMiddleware())
      .addHandler(api);

  test('options.writes persists every operation through its binding', () async {
    final handler = pipeline(
      beakApiRouter(
        registry: registry,
        dataSource: source,
        options: BeakCommitOptions(writes: _stampingWrites()),
      ),
    );

    expect((await commit(handler)).statusCode, 200);

    final page = await source.query(const BeakQuerySpec(table: 'notes'));
    expect(page.items.single['body']?.raw, 'stamped by the binding');
  });

  test('options.writes are validated against the registry at startup', () {
    final noBinding = BeakWriteBindings<_Write>(
      (binding) => const BeakWriteHandler.commands(
        actions: {BeakModelAction(name: 'ghost', label: 'Ghost'): _unused},
      ),
    );

    expect(
      () => beakApiRouter(
        registry: registry,
        dataSource: source,
        options: BeakCommitOptions(writes: noBinding),
      ),
      throwsA(isA<BeakConfigurationException>()),
    );
  });

  test('writes and executeOperation exclude each other', () {
    expect(
      () => beakApiRouter(
        registry: registry,
        dataSource: source,
        options: BeakCommitOptions(
          writes: _stampingWrites(),
          executeOperation: (context) async => null,
        ),
      ),
      throwsA(
        isA<BeakConfigurationException>().having(
          (error) => error.message,
          'message',
          contains('not both'),
        ),
      ),
    );
  });

  test('options.graphOnly closes the per-record routes', () async {
    final handler = pipeline(
      beakApiRouter(
        registry: registry,
        dataSource: source,
        options: const BeakCommitOptions(graphOnly: [NoteModel()]),
      ),
    );

    final response = await send(handler, 'POST', '/api/notes', {
      'id': 'n1',
      'title': 'Direct',
    });

    expect(response.statusCode, isNot(201));
    expect((await source.query(const BeakQuerySpec(table: 'notes'))).total, 0);
  });

  test('options.tables maps the receipts onto the host table', () async {
    await adapter.executeSchema(
      const SchemaDescriptor.createTable(
        table: 'host_receipts',
        columns: [
          SchemaColumn(name: 'key', type: ColumnType.text, isPrimaryKey: true),
          SchemaColumn(name: 'hash', type: ColumnType.text),
          SchemaColumn(name: 'request', type: ColumnType.text),
          SchemaColumn(name: 'result', type: ColumnType.text),
        ],
      ),
    );
    final handler = pipeline(
      beakApiRouter(
        registry: createApiRegistry(),
        dataSource: WormDataSource(createApiRegistry(), adapter: adapter),
        options: const BeakCommitOptions(
          tables: BeakFrameworkTables(
            receipts: BeakCommitReceiptTable(
              table: 'host_receipts',
              keyColumn: 'key',
              requestHashColumn: 'hash',
              requestJsonColumn: 'request',
              resultJsonColumn: 'result',
            ),
          ),
        ),
      ),
    );

    expect((await commit(handler)).statusCode, 200);

    final stored = await adapter.select(
      const QueryDescriptor(table: 'host_receipts'),
    );
    expect(stored, hasLength(1));
  });

  test(
    'the individual parameter wins over the same field of options',
    () async {
      final handler = pipeline(
        beakApiRouter(
          registry: registry,
          dataSource: source,
          options: const BeakCommitOptions(graphOnly: [NoteModel()]),
          executeOperation: (context) async =>
              BeakSaveOperationWrite.withValues(
                BeakRecord.fromRow({'body': 'from the parameter'}),
              ),
        ),
      );

      expect((await commit(handler)).statusCode, 200);

      final page = await source.query(const BeakQuerySpec(table: 'notes'));
      expect(page.items.single['body']?.raw, 'from the parameter');
    },
  );

  test('BeakServer and defaults.build pass options on to the router', () async {
    final host = BeakServeHost(
      registry: registry,
      environment: const {'DATABASE_URL': 'sqlite::memory:'},
      configure: (defaults) =>
          defaults.build(options: BeakCommitOptions(writes: _stampingWrites())),
    );
    final server = host.buildServer(adapter: adapter);

    expect((await commit(server.handler)).statusCode, 200);

    final page = await source.query(const BeakQuerySpec(table: 'notes'));
    expect(page.items.single['body']?.raw, 'stamped by the binding');
  });

  test('a behavior loading an undeclared relationship names it', () {
    final broken = BeakModelRegistry()..register(const _GhostLoadNotes());

    expect(
      () => beakApiRouter(
        registry: broken,
        dataSource: WormDataSource(broken, adapter: adapter),
      ),
      throwsA(
        isA<BeakConfigurationException>().having(
          (error) => error.message,
          'message',
          allOf(contains('notes'), contains('ghost')),
        ),
      ),
    );
  });
}

Future<BeakSaveOperationWrite?> _unused(
  BeakSaveOperationContext context,
) async => null;
