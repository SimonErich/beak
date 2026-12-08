part of 'beak_graph_commit_service.dart';

/// Who may save what: the up-front refusal of a graph, the per-operation
/// checks, row scopes, and what a receipt may show its reader.
extension _CommitAuthorization on BeakGraphCommitService {
  // The refusal of a first attempt, decided before anything is written: every
  // operation is authorized up front, so a refusal in the fourth leaves the
  // first three unwritten. A resumed save skips it, because the writes it made
  // stand and each remaining operation is authorized again as it is dispatched.
  Future<BeakSaveResult?> _refusalBeforeWrite(
    BeakSavePlan plan,
    BeakPrincipal? principal,
  ) async {
    try {
      for (final operation in plan.operations) {
        if (operation.expectedUpdatedAt != null &&
            source is! BeakConditionalWriteDataSource) {
          throw const BeakConfigurationException(_noConditionalWrites);
        }
        _authorizeInput(operation, principal);
        _authorizeTable(operation, principal);
      }
      // The records the plan names must be ones the caller may read, in scope
      // and present: an operation that could only fail once earlier ones have
      // written should fail now.
      for (final operation in plan.operations) {
        for (final ref in [
          if (operation.kind != BeakSaveOperationKind.create) operation.target,
          ?operation.owner,
          ?operation.related,
        ]) {
          if (ref.id != null) await _read(ref, const {}, source, principal);
        }
      }
      return null;
    } on BeakException catch (error, stackTrace) {
      _report(error, stackTrace);
      return _rejected(plan, error, BeakSaveMode.staged);
    }
  }

  void _authorizeInput(BeakSaveOperation op, BeakPrincipal? principal) {
    final access = BeakFieldAccess(
      registry: registry,
      policy: policy,
      principal: principal,
    );
    final target = registry.byTableOrThrow(op.target.table);
    access.requireWrite(target, {
      ...op.values.values.keys,
      ...op.references.keys,
    });
    if (op.owner case final parent?) {
      access.requireWrite(registry.byTableOrThrow(parent.table), [
        op.relationKey!,
      ]);
    }
    if (op.related != null) {
      access.requireWrite(target, [op.relationKey!]);
    }
  }

  // --8<-- [start:authorizeTable]
  /// The table-level decision for [op], taken before any behavior or
  /// `preparePlan` hook runs: app code must never execute (and reach
  /// non-transactional side effects) for a write the principal may not
  /// make. Each operation's dispatch repeats it with resolved identities.
  void _authorizeTable(BeakSaveOperation op, BeakPrincipal? principal) {
    final model = registry.byTableOrThrow(op.target.table);
    final Object? id = op.target.id;
    _require(switch (op.kind) {
      BeakSaveOperationKind.create => policy.canCreate(principal, model),
      BeakSaveOperationKind.delete =>
        id == null || policy.canDelete(principal, model, id),
      _ => id == null || policy.canUpdate(principal, model, id),
    }, principal);
    if (op.owner case BeakRecordRef(:final table, :final Object id)) {
      _require(
        policy.canUpdate(principal, registry.byTableOrThrow(table), id),
        principal,
      );
    }
  }
  // --8<-- [end:authorizeTable]

  Future<void> _authorizeReceipt(
    BeakSavePlan plan,
    BeakPrincipal? principal,
    BeakSaveResult result,
  ) async {
    for (final table in {
      plan.root.table,
      ...plan.operations.map((op) => op.target.table),
    }) {
      _require(
        policy.canView(principal, registry.byTableOrThrow(table)),
        principal,
      );
    }
    for (final outcome in result.outcomes) {
      if (outcome.status != BeakWriteOutcome.applied ||
          outcome.record == null ||
          outcome.resolvedId == null) {
        continue;
      }
      final op = plan.operations.firstWhere((op) => op.id == outcome.id);
      final scope = _scope(op.target.table, principal);
      if (scope != null) {
        await _service(
          op.target.table,
          source,
        ).getOne(outcome.resolvedId!, scope: scope);
      }
    }
  }

  BeakSaveResult _redact(
    BeakSaveResult result,
    BeakSavePlan plan,
    BeakPrincipal? principal,
  ) {
    final access = BeakFieldAccess(
      registry: registry,
      policy: policy,
      principal: principal,
    );
    Object? readableId(BeakOperationResult outcome) {
      if (outcome.resolvedId == null) return null;
      final model = registry.byTableOrThrow(
        plan.operations
            .firstWhere((operation) => operation.id == outcome.id)
            .target
            .table,
      );
      return policy.canView(principal, model) &&
              access.canReadColumn(model, model.primaryKey)
          ? outcome.resolvedId
          : null;
    }

    return BeakSaveResult(
      saveId: result.saveId,
      mode: result.mode,
      rootOperationId: result.rootOperationId,
      outcomes: [
        for (final outcome in result.outcomes)
          BeakOperationResult(
            id: outcome.id,
            status: outcome.status,
            draftId: outcome.draftId,
            resolvedId: readableId(outcome),
            table: outcome.table,
            error: outcome.error,
            reason: outcome.reason,
            record: outcome.record == null
                ? null
                : access.redact(
                    registry.byTableOrThrow(
                      plan.operations
                          .firstWhere((op) => op.id == outcome.id)
                          .target
                          .table,
                    ),
                    outcome.record!,
                  ),
          ),
      ],
    );
  }

  BeakFilter? _scope(String table, BeakPrincipal? principal) =>
      BeakQueryAuthorizer(
        registry: registry,
        policy: policy,
        principal: principal,
      ).scopeFor(registry.byTableOrThrow(table));

  Future<BeakRecord> _read(
    BeakRecordRef ref,
    Map<String, Object> identities,
    BeakDataSource data,
    BeakPrincipal? principal,
  ) async {
    _require(
      policy.canView(principal, registry.byTableOrThrow(ref.table)),
      principal,
    );
    return _service(
      ref.table,
      data,
    ).getOne(ref.resolve(identities), scope: _scope(ref.table, principal));
  }

  void _require(bool allowed, BeakPrincipal? principal) {
    if (allowed) return;
    if (principal == null) {
      throw const BeakAuthenticationException('Authentication is required.');
    }
    throw const BeakAuthorizationException('This operation is not permitted.');
  }

  // A write is judged on the record it leaves behind, so an operation cannot
  // plant a row in another owner's slice of the table, or hand one of the
  // caller's own rows away. An update that touches no column the scope reads
  // stays where it was, and is not judged again. Refused here, before the
  // dispatch, the operation is a definite rejection and never an unknown one.
  void _requireWithinScope(
    BeakModel model,
    BeakRecord? existing,
    BeakRecord values,
    BeakFilter? scope,
  ) {
    final BeakRecord image;
    if (existing == null) {
      image = values;
    } else if (values.values.keys.any(
      beakScopeColumnKeys(scope, model).contains,
    )) {
      image = BeakRecord(values: {...existing.values, ...values.values});
    } else {
      return;
    }
    if (!beakScopeAdmits(scope, image)) {
      throw BeakAuthorizationException(
        'The record would be outside your permitted scope of "${model.table}".',
      );
    }
  }

  Future<void> _requireMembership(
    BeakRecordRef parent,
    BeakRecordRef child,
    String relationKey,
    Map<String, Object> identities,
    BeakDataSource data,
    BeakPrincipal? principal,
  ) async {
    final model = registry.byTableOrThrow(parent.table);
    final childModel = registry.byTableOrThrow(child.table);
    final owner = BeakFieldFilter(
      column: model.primaryKey,
      operator: BeakOperator.eq,
      value: BeakValue.of(parent.resolve(identities)),
    );
    final BeakFilter? scope = _scope(parent.table, principal);
    final result = await _service(parent.table, data).query(
      model.query(
        // An owner outside the caller's row scope reports as missing, like
        // every other scoped read.
        filter: scope == null ? owner : BeakAndFilter([owner, scope]),
        relationLoads: [
          BeakRelationLoad(
            relationKey,
            filter: BeakFieldFilter(
              column: childModel.primaryKey,
              operator: BeakOperator.eq,
              value: BeakValue.of(child.resolve(identities)),
            ),
          ),
        ],
      ),
    );
    if (result.items.isEmpty ||
        (result.items.first.relations[relationKey]?.isEmpty ?? true)) {
      throw const BeakNotFoundException(
        'The related record does not belong to this owner.',
      );
    }
  }
}
