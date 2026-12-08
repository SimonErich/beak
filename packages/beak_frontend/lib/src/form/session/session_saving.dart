part of '../beak_form_session.dart';

/// Saving of a session: the save plan built from every draft, its submission
/// and receipt recovery, and applying a confirmed result back to the drafts.
extension _SessionSaving on BeakFormSession {
  BeakRecordRef _ref(BeakDraftRecord draft) => draft.id == null
      ? BeakRecordRef.draft(draft.model.table, draft.localId)
      : BeakRecordRef.existing(draft.model.table, draft.id!);

  BeakSavePlan _plan({
    BeakModelAction? action,
    BeakRecord arguments = const BeakRecord(values: {}),
  }) {
    final operations = <BeakSaveOperation>[];
    _operations.clear();
    final visited = <BeakDraftRecord>{};
    void walk(
      BeakDraftRecord draft, {
      BeakDraftRecord? owner,
      BeakToManyField? relation,
    }) {
      if (!visited.add(draft)) return;
      final dependencies = <String>[];
      final references = <String, BeakRecordRef>{};
      for (final entry in draft._linkedReferences.entries) {
        walk(entry.value);
        references[entry.key] = _ref(entry.value);
        if (entry.value.id == null) {
          dependencies.add('${entry.value.localId}:create');
        }
      }
      final visibleRelations = <String>{
        for (final placement in draft._placements)
          if (placement.visible(BeakFormReader(draft)) &&
              draft.visible(placement.node) &&
              draft._canValidate(placement.node))
            ...switch (placement.node) {
              BeakRelationInput(:final field) => [field.key],
              BeakRelationTable(:final field, readOnly: false) => [field.key],
              _ => <String>[],
            },
      };
      for (final entry in draft._createdSelections.entries) {
        if (draft.removed || !visibleRelations.contains(entry.key)) continue;
        walk(entry.value);
        final relation = draft.model.relationshipByKey(entry.key);
        if (relation is BeakBelongsTo) {
          references[relation.foreignKey] = _ref(entry.value);
          if (entry.value.id == null) {
            dependencies.add('${entry.value.localId}:create');
          }
        }
      }
      if (owner != null && relation != null && !draft.removed) {
        if (owner.id == null) dependencies.add('${owner.localId}:create');
        if (relation.relation case BeakHasMany(:final foreignKey)) {
          references[foreignKey] = _ref(owner);
        }
      }
      final kind = draft.removed
          ? (draft.deleteRemote
                ? BeakSaveOperationKind.delete
                : BeakSaveOperationKind.detach)
          : draft.id == null
          ? BeakSaveOperationKind.create
          : BeakSaveOperationKind.update;
      final operationId = '${draft.localId}:${kind.name}';
      if ((identical(draft, root) && action != null) ||
          draft.removed ||
          draft.id == null ||
          draft.controller.isDirty ||
          references.isNotEmpty) {
        operations.add(
          BeakSaveOperation(
            id: operationId,
            kind: kind,
            target: kind == BeakSaveOperationKind.detach
                ? _ref(owner!)
                : _ref(draft),
            values: draft.removed
                ? const BeakRecord(values: {})
                : draft.buildRecord(),
            references: references,
            dependsOn: dependencies,
            owner: owner == null || kind == BeakSaveOperationKind.detach
                ? null
                : _ref(owner),
            relationKey: relation?.key,
            expectedUpdatedAt: switch (draft
                .initialRecord[draft.model.updatedAtColumnKey]
                ?.raw) {
              final DateTime value => value,
              _ => null,
            },
            related: kind == BeakSaveOperationKind.detach ? _ref(draft) : null,
          ),
        );
        _operations[operationId] = draft;
      }
      if (draft.removed) return;
      for (final entry in draft._rows.entries) {
        if (!visibleRelations.contains(entry.key)) continue;
        for (final row in entry.value) {
          walk(row, owner: draft, relation: row.relation);
          if (!row.removed &&
              row.relation?.relation is BeakBelongsToMany &&
              row._needsAttach) {
            final attachId = '${row.localId}:attach';
            operations.add(
              BeakSaveOperation(
                id: attachId,
                kind: BeakSaveOperationKind.attach,
                target: _ref(draft),
                related: _ref(row),
                relationKey: row.relation!.key,
                dependsOn: [
                  if (draft.id == null) '${draft.localId}:create',
                  if (row.id == null) '${row.localId}:create',
                ],
              ),
            );
            _operations[attachId] = row;
          }
        }
      }
    }

    walk(root);
    return BeakSavePlan(
      saveId: '$_sessionId-${++_saveSequence}',
      root: _ref(root),
      operations: operations,
      action: action?.name,
      arguments: arguments,
    );
  }

  Future<BeakSaveResult?> _performSave({
    BeakModelAction? action,
    required BeakRecord arguments,
  }) async {
    _submitting.value = true;
    _error.value = null;
    final result = await repository
        .run<BeakSaveResult?>(() async {
          if (!await validate()) return null;
          final plan = _plan(action: action, arguments: arguments);
          _pending = await uploader?.prepare(plan) ?? plan;
          final source = repository.dataSource;
          _committer ??= switch (source) {
            final BeakCommitDataSource capable => capable,
            _ => BeakStagedCommitDataSource(source: source, registry: registry),
          };
          await _persistPendingDraft();
          uploader?.submitted(_pending!);
          _pendingSentHere = true;
          final receipt = await BeakFormCommitRepository(
            _committer!,
          ).commit(_pending!);
          uploader?.resolve(_pending!, receipt);
          return receipt;
        })
        .whenComplete(() {
          if (!_disposed) _submitting.value = false;
        });
    if (_disposed) return null;
    _submitting.value = false;
    switch (result) {
      case BeakOk(:final value):
        if (value != null) {
          _apply(value);
          await _persistSaveOutcome();
          await _refreshCommittedAction(value);
        }
        return value;
      case BeakErr(:final error):
        _error.value = error;
        await persistDraft();
        return null;
    }
  }

  Future<void> _performRecovery() async {
    _submitting.value = true;
    final pending = _pending!;
    final result = await repository
        .run(
          () => BeakFormCommitRepository(_committer!).recover(
            pending.saveId,
            operationIds: [
              for (final operation in pending.operations) operation.id,
            ],
            sentByThisSession: _pendingSentHere,
          ),
        )
        .whenComplete(() {
          if (!_disposed) _submitting.value = false;
        });
    if (result case BeakOk(:final value)) uploader?.resolve(_pending!, value);
    if (_disposed) return;
    _submitting.value = false;
    switch (result) {
      case BeakOk(:final value):
        _apply(value);
        await _persistSaveOutcome();
        await _refreshCommittedAction(value);
      case BeakErr(:final error):
        _error.value = error;
    }
  }

  Future<void> _refreshCommittedAction(BeakSaveResult result) async {
    // Commands may append history or update related records outside the local
    // graph. A receipt confirms writes, but need not contain loaded relations.
    // Never replace unsubmitted edits or reconcile an uncertain write by read.
    if (_disposed ||
        !result.complete ||
        _pending?.action == null ||
        recordId == null ||
        isDirty) {
      return;
    }
    _submitting.value = true;
    try {
      await load();
    } finally {
      if (!_disposed) {
        _submitting.value = false;
        if (!isDirty) allowExit();
      }
    }
  }

  void _apply(BeakSaveResult result) {
    _saveResult.value = result;
    for (final outcome in result.outcomes) {
      final draft = _operations[outcome.id];
      if (draft == null) continue;
      if (outcome.status == BeakWriteOutcome.applied) {
        if (outcome.id.endsWith(':attach')) {
          draft._needsAttach = false;
          continue;
        }
        if (draft.removed) {
          draft.parent?._rows[draft.relation?.key]?.remove(draft);
          draft.dispose();
        } else {
          draft.id = outcome.resolvedId ?? draft.id;
          final submitted = _pending?.operations
              .where((op) => op.id == outcome.id)
              .firstOrNull;
          // Commit responses may omit fields excluded from the submitted
          // layout. Keep their local values while accepting explicit server
          // values (including null) as the new baseline.
          final record = BeakRecord(
            values: {
              ...draft.snapshot.values,
              ...?submitted?.values.values,
              ...?outcome.record?.values,
            },
            relations: outcome.record?.relations ?? const {},
          );
          draft._initial = BeakRecord(
            values: record.values,
            relations: {...draft.snapshot.relations, ...record.relations},
          );
          draft.controller.prefill(record);
          draft.errors.clear();
        }
      } else if (outcome.error case final BeakSaveError failure) {
        draft.errors.addAll(failure.fieldErrors);
      }
    }
    // Resolve shared references before disposing their original create owners.
    for (final draft in _allDrafts()) {
      final resolved = <String>[];
      for (final entry in draft._linkedReferences.entries) {
        if (entry.value.id == null) continue;
        final relation = draft.model.relationships
            .whereType<BeakBelongsTo>()
            .firstWhere((relation) => relation.foreignKey == entry.key);
        draft._selected[relation.key] = entry.value.snapshot;
        final column = draft.model.columnByKey(entry.key);
        if (column != null && draft.controller.hasFieldFor(column)) {
          draft.controller.setValue<Object>(column, entry.value.id);
        }
        resolved.add(entry.key);
      }
      for (final key in resolved) {
        draft._linkedReferences.remove(key);
      }
    }
    for (final draft in _allDrafts()) {
      final saved = <String>[];
      for (final entry in draft._createdSelections.entries) {
        if (entry.value.id != null) {
          draft._selected[entry.key] = entry.value.snapshot;
          final relation = draft.model.relationshipByKey(entry.key);
          if (relation is BeakBelongsTo) {
            final column = draft.model.columnByKey(relation.foreignKey);
            if (column != null) {
              draft.controller.setValue<Object>(column, entry.value.id);
            }
          }
          saved.add(entry.key);
        }
      }
      for (final key in saved) {
        draft._createdSelections.remove(key)?.dispose();
      }
    }
    if (result.complete) _clearCommittedActionInput();
    _changed();
    if (result.complete && !isDirty) {
      allowExit();
    }
  }
}
