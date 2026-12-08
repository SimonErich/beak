/// A validation rule that loads a relation the model does not declare is a
/// mistake in the server's own configuration. A save meeting one fails with a
/// configuration error naming the model and the relation, not with a bare
/// `StateError` from an empty search.
library;

import 'package:beak_backend/beak_backend.dart';
import 'package:beak_core/beak_core.dart';
import 'package:test/test.dart';
import 'package:worm/worm.dart';

import '../../support/api_models.dart';

/// Loads a relation called `missing` that no model declares.
final class _LoadsMissingRelation extends BeakRecordRule {
  const _LoadsMissingRelation();

  @override
  List<BeakFieldRef<Object>> get fields => const [];

  @override
  List<BeakRelationLoad> get relationLoads => const [
    BeakRelationLoad('missing'),
  ];

  @override
  Map<String, List<String>> validate(BeakRecord record) => const {};
}

final class _Audit extends BeakModel {
  const _Audit();

  @override
  String get table => 'audits';

  @override
  String get displayColumnKey => 'id';

  @override
  List<BeakColumn> get columns => const [
    BeakStringColumn(key: 'id', label: 'Id'),
  ];

  @override
  List<BeakRecordRule> get validationRules => const [_LoadsMissingRelation()];
}

void main() {
  tearDown(Worm.reset);

  test('a rule loading an undeclared relation names the model and the '
      'relation', () async {
    final adapter = await createApiTestDatabase();
    await const BeakCommitReceiptsMigration().up(adapter);
    final registry = createApiRegistry()..register(const _Audit());
    final service = BeakGraphCommitService(
      registry: registry,
      source: WormDataSource(registry, adapter: adapter),
    );

    await expectLater(
      service.commit(
        BeakSavePlan(
          saveId: 'save-1',
          root: const BeakRecordRef.draft('notes', 'note'),
          operations: [
            BeakSaveOperation(
              id: 'note',
              kind: BeakSaveOperationKind.create,
              target: const BeakRecordRef.draft('notes', 'note'),
              values: BeakRecord.fromRow({'title': 'A note'}),
            ),
          ],
        ),
      ),
      throwsA(
        isA<BeakConfigurationException>().having(
          (error) => error.message,
          'message',
          allOf(contains('audits'), contains('"missing"')),
        ),
      ),
    );
  });
}
