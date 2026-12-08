part of 'beak_graph_commit_service.dart';

/// Dispatches one operation of a plan: authorization with resolved
/// identities, the domain hook, and the write itself.
extension _OperationRunner on BeakGraphCommitService {
  BeakResourceService _service(String table, BeakDataSource data) =>
      BeakResourceService(
        registry.byTableOrThrow(table),
        data,
        deferRecordRules: commitCapabilities.atomicGraph,
        registry: registry,
        now: _now,
        generateId: _generateId,
      );

  Future<BeakOperationResult> _run(
    BeakSaveOperation op,
    Map<String, Object> identities,
    BeakDataSource data,
    BeakPrincipal? principal, {
    BeakSaveOperation? input,
    BeakSavePlan? plan,
  }) async {
    var dispatched = false;
    try {
      if (input != null) _authorizeInput(input, principal);
      final model = registry.byTableOrThrow(op.target.table);
      final service = _service(model.table, data);
      final resolvedValues = op.resolveValues(registry, identities);
      var values = op.kind == BeakSaveOperationKind.create
          ? service.prepareCreate(resolvedValues)
          : resolvedValues;
      final id = op.kind == BeakSaveOperationKind.create
          ? null
          : op.target.resolve(identities);
      final allowed = switch (op.kind) {
        BeakSaveOperationKind.create => policy.canCreate(principal, model),
        BeakSaveOperationKind.delete => policy.canDelete(principal, model, id!),
        _ => policy.canUpdate(principal, model, id!),
      };
      _require(allowed, principal);
      final existing = id == null
          ? null
          : await _read(op.target, identities, data, principal);
      if (op.owner case final BeakRecordRef parent) {
        await _read(parent, identities, data, principal);
        _require(
          policy.canUpdate(
            principal,
            registry.byTableOrThrow(parent.table),
            parent.resolve(identities),
          ),
          principal,
        );
        final ownership = registry
            .byTableOrThrow(parent.table)
            .relationshipByKey(op.relationKey!);
        if (op.kind == BeakSaveOperationKind.delete &&
            switch (ownership) {
              BeakChildRelationship(owned: true) => false,
              _ => true,
            }) {
          throw const BeakValidationException(
            'Only explicitly owned relationships may delete their rows.',
          );
        }
        if (op.kind != BeakSaveOperationKind.create) {
          await _requireMembership(
            parent,
            op.target,
            op.relationKey!,
            identities,
            data,
            principal,
          );
          final relation = registry
              .byTableOrThrow(parent.table)
              .relationshipByKey(op.relationKey!);
          final foreignKey = switch (relation) {
            BeakChildRelationship(:final foreignKey) => foreignKey,
            _ => null,
          };
          if (foreignKey != null &&
              values.values.containsKey(foreignKey) &&
              values[foreignKey]?.raw != parent.resolve(identities)) {
            throw const BeakValidationException(
              'An owned row cannot change its owner.',
            );
          }
        }
      }
      if (op.kind == BeakSaveOperationKind.create ||
          op.kind == BeakSaveOperationKind.update) {
        _validation.validate(
          model,
          values,
          isCreate: op.kind == BeakSaveOperationKind.create,
          includeRecordRules: false,
        );
        if (op.kind == BeakSaveOperationKind.update &&
            op.expectedUpdatedAt != null) {
          // The revision guard writes with SQL of its own, so `service.update`
          // never sees this change. Over a source without a transaction there
          // is no final pass either: the record rules and the asynchronous
          // checks run here, before anything is written.
          await service.validateCandidate(
            values,
            recordId: id,
            scope: _scope(model.table, principal),
          );
        }
        for (final relation in model.relationships.whereType<BeakBelongsTo>()) {
          final foreign = values[relation.foreignKey]?.raw;
          if (foreign != null) {
            await _read(
              BeakRecordRef.existing(relation.relatedTable, foreign),
              identities,
              data,
              principal,
            );
          }
        }
        _requireWithinScope(
          model,
          existing,
          values,
          _scope(model.table, principal),
        );
      }
      if (op.related case final BeakRecordRef related) {
        final child = await _read(related, identities, data, principal);
        final relation = model.relationshipByKey(op.relationKey!);
        if (relation is BeakHasMany) {
          _require(
            policy.canUpdate(
              principal,
              registry.byTableOrThrow(related.table),
              related.resolve(identities),
            ),
            principal,
          );
          final previousOwner = child[relation.foreignKey]?.raw;
          if (op.kind == BeakSaveOperationKind.attach &&
              previousOwner != null &&
              previousOwner != id) {
            throw const BeakValidationException(
              'The related row already belongs to another owner.',
            );
          }
          if (op.kind == BeakSaveOperationKind.detach &&
              registry
                      .byTableOrThrow(related.table)
                      .columnByKey(relation.foreignKey)
                      ?.rules
                      .any((rule) => rule is BeakRequired) ==
                  true) {
            throw const BeakValidationException(
              'This required relationship cannot be removed.',
            );
          }
        }
        if (op.kind == BeakSaveOperationKind.detach) {
          await _requireMembership(
            op.target,
            related,
            op.relationKey!,
            identities,
            data,
            principal,
          );
        }
      }
      if (op.expectedUpdatedAt != null &&
          op.kind != BeakSaveOperationKind.update &&
          op.kind != BeakSaveOperationKind.delete) {
        throw const BeakValidationException(
          'Version preconditions require an update or delete.',
        );
      }
      BeakSaveOperationWrite? delegated;
      if (executeOperation != null && plan != null && data is WormDataSource) {
        if (op.expectedUpdatedAt case final DateTime expected) {
          // An exact no-op UPDATE locks the revision until commit without
          // stamping over the domain use case's resulting write.
          await data.updateIfUnchanged(
            model.table,
            id!,
            const BeakRecord(values: {}),
            expectedUpdatedAt: expected,
          );
        }
        dispatched = true;
        try {
          delegated = await executeOperation!(
            BeakSaveOperationContext(
              plan: plan,
              operation: op,
              model: model,
              values: values,
              existing: existing,
              id: id,
              transaction: data,
              principal: principal,
            ),
          );
        } on Object catch (error, stackTrace) {
          throw _mapped(error, stackTrace);
        }
      }
      if (delegated?.values case final BeakRecord derived) {
        if ((op.kind != BeakSaveOperationKind.create &&
                op.kind != BeakSaveOperationKind.update) ||
            derived.relations.isNotEmpty) {
          throw const BeakInternalException(
            'Derived values require a scalar create or update.',
          );
        }
        final merged = BeakRecord(
          values: {...values.values, ...derived.values},
        );
        final identity = model.primaryKeyOf(merged);
        if (derived.values.containsKey(model.primaryKey.key) &&
            identity != (id ?? model.primaryKeyOf(values))) {
          throw const BeakInternalException(
            'Derived values cannot replace record identity.',
          );
        }
        _validation.validate(
          model,
          merged,
          isCreate: op.kind == BeakSaveOperationKind.create,
          includeRecordRules: false,
        );
        _requireWithinScope(
          model,
          existing,
          merged,
          _scope(model.table, principal),
        );
        for (final relation in model.relationships.whereType<BeakBelongsTo>()) {
          if (!derived.values.containsKey(relation.foreignKey)) continue;
          if (merged[relation.foreignKey]?.raw case final Object foreign) {
            await _read(
              BeakRecordRef.existing(relation.relatedTable, foreign),
              identities,
              data,
              principal,
            );
          }
        }
        values = merged;
        delegated = null;
      }
      dispatched = true;
      BeakRecord? record;
      Object? resolvedId = id;
      if (delegated != null) {
        if (op.kind == BeakSaveOperationKind.create ||
            op.kind == BeakSaveOperationKind.update) {
          final persisted = delegated.record;
          final identity = switch (delegated.persistedId) {
            final Object stored => _storedIdentity(model, stored),
            null => persisted == null ? null : model.primaryKeyOf(persisted),
          };
          if (identity == null ||
              (op.kind == BeakSaveOperationKind.update &&
                  '$identity' != '$id')) {
            throw const BeakInternalException(
              'A delegated save must return its persisted target record.',
            );
          }
          resolvedId = identity;
          try {
            record = await service.getOne(
              identity,
              scope: _scope(model.table, principal),
            );
          } on BeakNotFoundException {
            if (delegated.persistedId == null) rethrow;
            throw const BeakInternalException(
              'A delegated save named a record that is not stored.',
            );
          }
          if (op.kind == BeakSaveOperationKind.update &&
              model.columnByKey(model.updatedAtColumnKey)
                  is BeakDateTimeColumn) {
            final before = switch (existing?[model.updatedAtColumnKey]) {
              BeakDateTimeValue(:final value) => value,
              _ => null,
            };
            final after = switch (record[model.updatedAtColumnKey]) {
              BeakDateTimeValue(:final value) => value,
              _ => null,
            };
            if (after == null ||
                before == null ||
                after.millisecondsSinceEpoch <= before.millisecondsSinceEpoch) {
              // Domain use cases may not own audit timestamps. Advance only
              // the revision, preserving every calculated domain field.
              record = await data.update(
                model.table,
                identity,
                BeakRecord(
                  values: {
                    model.updatedAtColumnKey: BeakDateTimeValue(
                      beakRevisionTimestamp(_now(), previous: before),
                    ),
                  },
                ),
              );
            }
          }
        }
      } else {
        switch (op.kind) {
          case BeakSaveOperationKind.create:
            record = await service.create(values);
            resolvedId = model.primaryKeyOf(record);
          case BeakSaveOperationKind.update:
            if (op.expectedUpdatedAt case final DateTime expected) {
              record = await _requireConditionalWrites(data).updateIfUnchanged(
                model.table,
                id!,
                values,
                expectedUpdatedAt: expected,
              );
            } else if (values.values.entries.every(
              (entry) => entry.value == existing?[entry.key],
            )) {
              // Populated forms also submit unchanged owned rows. Their receipt
              // remains applied, but there is no new revision or snapshot write.
              record = existing;
            } else {
              record = await service.update(
                id!,
                values,
                scope: _scope(model.table, principal),
              );
            }
          case BeakSaveOperationKind.delete:
            if (op.expectedUpdatedAt case final DateTime expected) {
              await _requireConditionalWrites(data).deleteIfUnchanged(
                model.table,
                id!,
                expectedUpdatedAt: expected,
              );
            } else {
              await service.delete(id!, scope: _scope(model.table, principal));
            }
          case BeakSaveOperationKind.attach:
            await service.attach(id!, op.relationKey!, [
              op.related!.resolve(identities),
            ]);
          case BeakSaveOperationKind.detach:
            await service.detach(id!, op.relationKey!, [
              op.related!.resolve(identities),
            ]);
        }
      }
      return BeakOperationResult(
        id: op.id,
        table: op.target.table,
        status: BeakWriteOutcome.applied,
        draftId: op.kind == BeakSaveOperationKind.create
            ? op.target.draftId
            : null,
        resolvedId: resolvedId,
        record: record,
      );
    } on Object catch (error, stackTrace) {
      final cause = switch (error) {
        _UnappliedWrite(:final error) => error,
        _ =>
          beakRefusalOf(
                error,
                registry.byTable(op.target.table),
                removing: op.kind == BeakSaveOperationKind.delete,
              ) ??
              error,
      };
      _report(cause, stackTrace);
      // Past the dispatch only a refusal is certain: a rule, a lookup or the
      // store said no, so nothing was written. Anything else may have left a
      // write behind, and only a replay of the receipt can tell.
      final bool refused = switch (cause) {
        BeakValidationException() ||
        BeakNotFoundException() ||
        BeakConflictException() ||
        BeakAuthenticationException() ||
        BeakAuthorizationException() => true,
        _ => false,
      };
      final bool certain = !dispatched || refused;
      return BeakOperationResult(
        id: op.id,
        status: certain ? BeakWriteOutcome.unapplied : BeakWriteOutcome.unknown,
        reason: certain ? BeakOperationReason.rejected : null,
        error: BeakSaveError.fromException(cause),
      );
    }
  }

  // A version precondition needs a source that checks it and writes in one
  // step; any other source refuses the write before it is dispatched.
  BeakConditionalWriteDataSource _requireConditionalWrites(
    BeakDataSource data,
  ) => switch (data) {
    final BeakConditionalWriteDataSource conditional => conditional,
    _ => throw const _UnappliedWrite(
      BeakConfigurationException(_noConditionalWrites),
    ),
  };
}

// The key a domain write named, in the form the model stores it: text for a
// string key (a `UuidValue` prints as its canonical text), a number for an
// integer key.
Object _storedIdentity(BeakModel model, Object id) =>
    model.primaryKey is BeakIntColumn
    ? (id is int ? id : int.tryParse('$id') ?? id)
    : id.toString();

const String _noConditionalWrites =
    'This provider does not support conditional graph writes.';

final class _UnappliedWrite implements Exception {
  const _UnappliedWrite(this.error);
  final BeakException error;
}
