import 'dart:convert';

import 'package:beak_backend/beak_backend.dart';
import 'package:beak_test/beak_test.dart';
import 'package:test/test.dart';
import 'package:worm/worm.dart';

import '../../support/api_models.dart';

void main() {
  late BeakRecordingDataSource source;
  late Handler handler;

  setUp(() async {
    Worm.seedRandom(42);
    final adapter = await createApiTestDatabase();
    final registry = createApiRegistry();
    source = BeakRecordingDataSource(
      WormDataSource(registry, adapter: adapter),
    );
    handler = const Pipeline()
        .addMiddleware(beakJsonMiddleware())
        .addMiddleware(beakErrorMappingMiddleware())
        .addHandler(beakApiRouter(registry: registry, dataSource: source));
    await adapter.insert(
      const InsertDescriptor(
        table: 'notes',
        values: {'id': 'n1', 'title': 'T'},
      ),
    );
    for (final id in ['l1', 'l2', 'l3']) {
      await adapter.insert(
        InsertDescriptor(table: 'labels', values: {'id': id, 'name': id}),
      );
    }
  });

  tearDown(Worm.reset);

  Future<Response> attach(List<String> ids) async => handler(
    Request(
      'POST',
      Uri.parse('http://localhost/api/notes/n1/relations/labels/attach'),
      body: jsonEncode({'ids': ids}),
    ),
  );

  test('attaching many ids checks them with one batch read', () async {
    final response = await attach(['l1', 'l2', 'l3']);

    expect(response.statusCode, 204);
    expect(source.getOneCalls.where((call) => call.$1 == 'labels'), isEmpty);
    expect(
      source.batchGetCalls.where((call) => call.$1 == 'labels'),
      hasLength(1),
    );
  });

  test('an id that names no record is a 404 naming it', () async {
    final response = await attach(['l1', 'ghost']);

    expect(response.statusCode, 404);
    expect(await response.readAsString(), contains('ghost'));
    expect(source.attachCalls, isEmpty);
  });
}
