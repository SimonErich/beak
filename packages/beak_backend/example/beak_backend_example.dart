import 'dart:convert';
import 'dart:io';

import 'package:beak_backend/beak_backend.dart';
import 'package:beak_core/beak_core.dart';
import 'package:worm/worm.dart';

/// One model with a required title and a string primary key.
final class _NoteModel extends BeakModel {
  const _NoteModel();

  @override
  String get table => 'notes';

  @override
  String get displayColumnKey => 'title';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
    BeakStringColumn(key: 'title', label: 'Title', rules: [BeakRequired()]),
  ];
}

/// Mounts the generated REST API for one model over an in-memory database,
/// creates a note through it and reads the notes back.
///
/// ```console
/// $ dart run example/beak_backend_example.dart
/// 201 {"values":{"id":"n1","title":"Hello"},"relations":{}}
/// 200 1 note
/// ```
///
/// The server's request log goes to stderr and is left out above.
Future<void> main() async {
  final InMemoryAdapter adapter = InMemoryAdapter();
  await adapter.connect();
  await adapter.executeSchema(
    const SchemaDescriptor.createTable(
      table: 'notes',
      columns: [
        SchemaColumn(name: 'id', type: ColumnType.text, isPrimaryKey: true),
        SchemaColumn(name: 'title', type: ColumnType.text),
      ],
    ),
  );
  await Worm.initialize(
    config: const WormConfig(),
    adapters: <String, DatabaseAdapter>{'default': adapter},
  );

  final BeakModelRegistry registry = BeakModelRegistry()
    ..register(const _NoteModel());
  final BeakServer server = BeakServer(
    config: BeakBackendConfig(databaseUrl: Uri.parse('sqlite::memory:')),
    registry: registry,
    dataSource: WormDataSource(registry, adapter: adapter),
  );

  final Response created = await server.handler(
    Request(
      'POST',
      Uri.parse('http://localhost/api/notes'),
      body: jsonEncode({'id': 'n1', 'title': 'Hello'}),
    ),
  );
  stdout.writeln('${created.statusCode} ${await created.readAsString()}');

  final Response page = await server.handler(
    Request(
      'POST',
      Uri.parse('http://localhost/api/notes/query'),
      body: jsonEncode(const BeakQuerySpec(table: 'notes').toJson()),
    ),
  );
  final Object? decoded = jsonDecode(await page.readAsString());
  final int total = switch (decoded) {
    {'total': final int total} => total,
    _ => 0,
  };
  stdout.writeln('${page.statusCode} $total note');
  await Worm.reset();
}
