part of 'beak_graph_commit_service.dart';

/// Validates the graph a save leaves behind, including the records whose
/// rules depend on the ones it wrote.
extension _GraphValidation on BeakGraphCommitService {
  // Resolve inverse dependencies from the rules themselves. This also handles
  // unidirectional has-many declarations and nested/many-to-many field paths.
  Future<List<BeakRecordRef>> _validationParents(
    Iterable<BeakRecordRef> targets,
    WormDataSource data,
  ) async {
    final parents = <BeakRecordRef>[];
    for (final target in targets) {
      for (final model in registry.all) {
        final paths = <String>{};
        void collect(
          BeakModel current,
          List<BeakRelationLoad> loads,
          List<String> path,
        ) {
          for (final load in loads) {
            final relation =
                current.relationshipByKey(load.relationKey) ??
                (throw BeakConfigurationException(
                  'A validation rule of "${model.table}" loads the relation '
                  '"${load.relationKey}", which "${current.table}" does not '
                  'declare.',
                ));
            final related = registry.byTableOrThrow(relation.relatedTable);
            final next = [...path, relation.key];
            if (related.table == target.table) {
              paths.add([...next, related.primaryKey.key].join('.'));
            }
            collect(related, load.nested, next);
          }
        }

        collect(model, [
          for (final rule in model.validationRules) ...rule.relationLoads,
          // Suggestions are defaults for an editor, not inverse write triggers.
          // Only derived values must update when a referenced record changes.
          ...BeakModelBehavior(
            values: [
              for (final value in model.behavior.values)
                if (value.lifecycle == BeakValueLifecycle.derived) value,
            ],
          ).relationLoads,
        ], const []);
        if (paths.isEmpty) continue;
        var page = 1;
        while (true) {
          final matches = await data.query(
            model.query(
              filter: BeakOrFilter([
                for (final path in paths)
                  BeakFieldFilter.forKey(
                    path,
                    BeakOperator.eq,
                    BeakValue.of(target.id),
                  ),
              ]),
              pagination: BeakPagination(page: page, perPage: 100),
            ),
          );
          for (final row in matches.items) {
            parents.add(
              BeakRecordRef.existing(model.table, model.primaryKeyOf(row)!),
            );
          }
          if (matches.items.length < 100) break;
          page++;
        }
      }
    }
    return parents;
  }

  Future<void> _validateFinalGraph(
    BeakSavePlan plan,
    BeakSaveResult result,
    WormDataSource data,
    BeakPrincipal? principal,
    List<BeakRecordRef> previousParents,
  ) async {
    final refs = <(String, Object), BeakRecordRef>{};
    // The records the plan names are the caller's own: they were read through
    // the caller's row scope, and are judged through it. A record that only
    // depends on one of them may belong to anyone, and its rules are invariants
    // of the stored data, so it is judged whole.
    final named = <(String, Object)>{};
    void add(BeakRecordRef ref, {bool dependent = false}) {
      final id = ref.resolve(result.identities);
      refs[(ref.table, id)] = BeakRecordRef.existing(ref.table, id);
      if (!dependent) named.add((ref.table, id));
    }

    add(plan.root);
    for (final op in plan.operations) {
      if (op.kind != BeakSaveOperationKind.delete) add(op.target);
      if (op.owner case final BeakRecordRef owner) add(owner);
      if (op.related case final BeakRecordRef related) add(related);
    }
    for (final parent in previousParents) {
      add(parent, dependent: true);
    }
    final affected = await _validationParents(
      refs.values.toList(growable: false),
      data,
    );
    for (final parent in affected) {
      add(parent, dependent: true);
    }
    final authorizer = BeakQueryAuthorizer(
      registry: registry,
      policy: policy,
      principal: principal,
    );
    for (final ref in refs.values) {
      final model = registry.byTableOrThrow(ref.table);
      if (model.validationRules.isEmpty &&
          !model.columns.any((column) => column.unique) &&
          !model.relationships.any((relation) => relation is BeakBelongsTo)) {
        continue;
      }
      final record = await data.getOne(ref.table, ref.id!);
      if (record == null) continue;
      final bool own = named.contains((ref.table, ref.id!));
      try {
        await BeakResourceService(
          model,
          data,
          registry: registry,
          now: _now,
          generateId: _generateId,
        ).validateCandidate(
          record,
          recordId: ref.id,
          scope: own ? authorizer.scopeFor(model) : null,
          validationQuery: own
              ? beakValidationQuery(
                  model: model,
                  data: data,
                  authorizer: authorizer,
                )
              : null,
        );
      } on BeakException catch (error, stackTrace) {
        _report(error, stackTrace);
        final operation = plan.operations
            .where(
              (op) =>
                  op.target.table == ref.table &&
                  op.target.resolve(result.identities) == ref.id,
            )
            .firstOrNull;
        throw _Rollback(
          _rejected(
            plan,
            error,
            BeakSaveMode.atomic,
            errorOperationId: operation?.id,
          ),
        );
      }
    }
  }
}
