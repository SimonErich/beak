part of 'beak_graph_commit_service.dart';

/// The receipt a graph save leaves: its key and request hash, the durable
/// row or the staged entry that holds it, and the result it records.
extension _CommitReceipts on BeakGraphCommitService {
  /// The receipt a competing process stored under [key], returned as ours, or
  /// `null` when there is none.
  Future<BeakSaveResult?> _winnerOf(
    WormDataSource worm,
    String key,
    String hash,
    BeakPrincipal? principal,
  ) async {
    final winner = await _receipt(worm.adapter, key);
    if (winner == null) return null;
    if (winner[receipts.requestHashColumn] != hash) {
      throw const BeakConflictException(
        'Save identity was reused with different content.',
      );
    }
    final result = _decodeReceipt(winner);
    await _authorizeReceipt(
      BeakSavePlan.fromJson(_decodeMap(winner[receipts.requestJsonColumn])),
      principal,
      result,
    );
    return result;
  }

  // A save the policy refused as a whole reached no data, so it has nothing to
  // replay and earns no receipt. Storing one per attempt would let anyone who
  // can reach the endpoint grow the receipt table, or push the receipts of
  // real saves out of a bounded store. The same save id is decided afresh.
  bool _refusedByPolicy(BeakSaveResult result) {
    final codes = [
      for (final outcome in result.outcomes)
        if (outcome.error case final BeakSaveError error) error.code,
    ];
    return codes.isNotEmpty &&
        codes.every(
          (code) =>
              code == BeakErrorCode.authentication ||
              code == BeakErrorCode.authorization,
        );
  }

  void _keepStaged(String key, _StagedReceipt receipt) {
    _stagedReceipts
      ..remove(key)
      ..[key] = receipt;
    while (_stagedReceipts.length > maxStagedReceipts) {
      _stagedReceipts.remove(_stagedReceipts.keys.first);
    }
  }

  /// The receipt of a graph refused as a whole: nothing was written, or what
  /// was is rolled back, and the operation [errorOperationId] (by default the
  /// first one) carries the reason.
  BeakSaveResult _rejected(
    BeakSavePlan plan,
    BeakException error,
    BeakSaveMode mode, {
    String? errorOperationId,
  }) {
    final String failed = errorOperationId ?? plan.operations.first.id;
    return BeakSaveResult(
      saveId: plan.saveId,
      mode: mode,
      outcomes: [
        for (final operation in plan.orderedOperations(registry))
          BeakOperationResult(
            id: operation.id,
            status: BeakWriteOutcome.unapplied,
            reason: BeakOperationReason.rejected,
            error: operation.id == failed
                ? BeakSaveError.fromException(error)
                : null,
          ),
      ],
    );
  }

  BeakSaveResult _pending(BeakSavePlan plan) => BeakSaveResult(
    saveId: plan.saveId,
    mode: commitCapabilities.atomicGraph
        ? BeakSaveMode.atomic
        : BeakSaveMode.staged,
    outcomes: [
      for (final op in plan.orderedOperations(registry))
        BeakOperationResult(
          id: op.id,
          status: BeakWriteOutcome.unapplied,
          reason: BeakOperationReason.notStarted,
        ),
    ],
  );

  Future<(BeakSavePlan, BeakSaveResult)> _durableReceiptOf(
    WormDataSource worm,
    String key,
    String saveId,
  ) async {
    final receipt = await _receipt(worm.adapter, key);
    if (receipt == null) {
      throw BeakNotFoundException('No receipt for save "$saveId".');
    }
    return (
      BeakSavePlan.fromJson(_decodeMap(receipt[receipts.requestJsonColumn])),
      _decodeReceipt(receipt),
    );
  }

  (BeakSavePlan, BeakSaveResult) _stagedReceiptOf(String key, String saveId) {
    final _StagedReceipt? receipt = _stagedReceipts[key];
    if (receipt == null) {
      throw BeakNotFoundException('No receipt for save "$saveId".');
    }
    return (receipt.plan, receipt.result);
  }

  // --8<-- [start:receiptKey]
  String _key(String saveId, BeakPrincipal? principal) => sha256
      .convert(utf8.encode(jsonEncode([principal?.id, saveId])))
      .toString();
  // --8<-- [end:receiptKey]

  // The receipt key of [plan] for [principal], and the hash of the whole
  // request, which tells a replay from a save id reused for other content.
  ({String key, String hash}) _identify(
    BeakSavePlan plan,
    BeakPrincipal? principal,
  ) => (
    key: _key(plan.saveId, principal),
    hash: sha256
        .convert(utf8.encode(beakCanonicalJson(plan.toJson())))
        .toString(),
  );

  Future<Map<String, Object?>?> _receipt(DatabaseAdapter adapter, String key) =>
      adapter.selectOne(
        QueryDescriptor(
          table: receipts.table,
          where: StringField(receipts.keyColumn).eq(key),
          limit: 1,
        ),
      );

  Future<void> _insertReceipt(
    DatabaseAdapter adapter,
    String key,
    String request,
    String hash,
    BeakSaveResult result,
  ) async {
    await adapter.insert(
      InsertDescriptor(
        table: receipts.table,
        values: {
          receipts.keyColumn: key,
          receipts.requestHashColumn: hash,
          receipts.requestJsonColumn: request,
          receipts.resultJsonColumn: _encodeResult(result),
          if (receipts.createdAtColumn case final String createdAt)
            createdAt: _now().toUtc(),
        },
      ),
    );
  }

  Future<void> _writeReceipt(
    DatabaseAdapter adapter,
    String key,
    BeakSaveResult result, {
    String? expectedJson,
  }) async {
    var predicate = StringField(receipts.keyColumn).eq(key);
    if (expectedJson != null) {
      predicate = predicate.and(
        StringField(receipts.resultJsonColumn).eq(expectedJson),
      );
    }
    final affected = await adapter.update(
      UpdateDescriptor(
        table: receipts.table,
        values: {receipts.resultJsonColumn: _encodeResult(result)},
        where: predicate,
      ),
    );
    if (affected != 1) {
      throw const BeakConflictException(
        'This save is already being resumed elsewhere.',
      );
    }
  }

  // A receipt outlives the request it answers, so it never keeps a password:
  // the values of password columns are left out of the plan and the records
  // it stores. The request hash is taken from the whole plan, so a replay
  // that changes the password is still a different request.
  String _encodeRequest(BeakSavePlan plan) =>
      beakCanonicalJson(_withoutSecrets(plan).toJson());

  String _encodeResult(BeakSaveResult result) =>
      jsonEncode(_resultWithoutSecrets(result).toJson());

  BeakSavePlan _withoutSecrets(BeakSavePlan plan) => BeakSavePlan(
    saveId: plan.saveId,
    root: plan.root,
    action: plan.action,
    arguments: _recordWithoutSecrets(_actionInput(plan), plan.arguments),
    operations: [
      for (final op in plan.operations)
        BeakSaveOperation(
          id: op.id,
          kind: op.kind,
          target: op.target,
          values: _recordWithoutSecrets(
            registry.byTable(op.target.table),
            op.values,
          ),
          references: op.references,
          dependsOn: op.dependsOn,
          owner: op.owner,
          relationKey: op.relationKey,
          related: op.related,
          expectedUpdatedAt: op.expectedUpdatedAt,
        ),
    ],
  );

  BeakSaveResult _resultWithoutSecrets(BeakSaveResult result) => BeakSaveResult(
    saveId: result.saveId,
    mode: result.mode,
    rootOperationId: result.rootOperationId,
    outcomes: [
      for (final outcome in result.outcomes)
        BeakOperationResult(
          id: outcome.id,
          status: outcome.status,
          draftId: outcome.draftId,
          resolvedId: outcome.resolvedId,
          table: outcome.table,
          error: outcome.error,
          reason: outcome.reason,
          record: switch ((outcome.record, outcome.table)) {
            (final BeakRecord record, final String table) =>
              _recordWithoutSecrets(registry.byTable(table), record),
            (final BeakRecord? record, _) => record,
          },
        ),
    ],
  );

  // The input model of the plan's named action, or `null`; an action this
  // registry does not declare is refused later, not here.
  BeakModel? _actionInput(BeakSavePlan plan) {
    final String? name = plan.action;
    if (name == null) return null;
    return registry
        .byTable(plan.root.table)
        ?.behavior
        .actions
        .where((action) => action.name == name)
        .firstOrNull
        ?.inputModel;
  }

  BeakRecord _recordWithoutSecrets(BeakModel? model, BeakRecord record) {
    if (model == null) return record;
    return BeakRecord(
      values: {
        for (final entry in record.values.entries)
          if (model.columnByKey(entry.key)?.semantic.kind !=
              BeakSemanticKind.password)
            entry.key: entry.value,
      },
      relations: {
        for (final entry in record.relations.entries)
          entry.key: [
            for (final related in entry.value)
              _recordWithoutSecrets(switch (model.relationshipByKey(
                entry.key,
              )) {
                final BeakRelationship relation => registry.byTable(
                  relation.relatedTable,
                ),
                null => null,
              }, related),
          ],
      },
    );
  }

  BeakSaveResult _decodeReceipt(Map<String, Object?> receipt) =>
      BeakSaveResult.fromJson(_decodeMap(receipt[receipts.resultJsonColumn]));

  Map<String, Object?> _decodeMap(Object? value) {
    if (value is String) {
      final Object? decoded = jsonDecode(value);
      if (decoded is Map<String, Object?>) return decoded;
    }
    throw const BeakConfigurationException('Malformed durable save receipt.');
  }
}

/// A save kept in memory for a source that has no receipt table.
typedef _StagedReceipt = ({
  String hash,
  BeakSavePlan plan,
  BeakSaveResult result,
});
