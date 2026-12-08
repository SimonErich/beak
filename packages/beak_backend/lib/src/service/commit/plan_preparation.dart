part of 'beak_graph_commit_service.dart';

/// Turns a requested plan into the one that runs: behaviors, actions, tree
/// rules and the `preparePlan` hook, inside the save transaction.
extension _PlanPreparation on BeakGraphCommitService {
  // A plan that decodes but cannot be ordered (unknown field or table,
  // duplicate id, cycle) is the caller's mistake, not a broken setup.
  void _requireExecutablePlan(BeakSavePlan plan) {
    try {
      plan.orderedOperations(registry);
    } on BeakConfigurationException catch (error) {
      throw BeakValidationException('Invalid save plan: ${error.message}');
    }
  }

  void _requireNoGraphPreparation(BeakSavePlan plan) {
    // Only a caller can ask for an action a source cannot run: a server that
    // could not run its own behaviors or hooks fails as configured, below.
    if (plan.action != null) {
      throw const BeakValidationException(
        'This data source cannot run a named action: actions need a '
        'transactional data source.',
      );
    }
    if (preparePlan != null ||
        finalizePlan != null ||
        executeOperation != null ||
        registry.all.any((model) => !model.behavior.isEmpty) ||
        registry.all.any(
          (model) => model.validationRules.any(
            (rule) => rule.relationLoads.isNotEmpty,
          ),
        )) {
      throw const BeakConfigurationException(
        'Graph preparation requires a transactional data source.',
      );
    }
  }

  // Converts a host exception through [mapException]; a host that returns
  // nothing has chosen to let the original failure through.
  Object _mapped(Object error, StackTrace stackTrace) =>
      mapException?.call(error, stackTrace) ?? error;

  // --8<-- [start:prepareGraph]
  Future<BeakSavePlan> _prepare(
    BeakSavePlan plan,
    WormDataSource transactional,
    BeakPrincipal? principal,
  ) async {
    try {
      for (final operation in plan.operations) {
        _authorizeInput(operation, principal);
        _authorizeTable(operation, principal);
      }
      final prepared = await _prepareBehavior(plan, transactional, principal);
      final shaped = await applyBeakTreeRules(
        trees,
        prepared,
        transactional,
        registry,
      );
      try {
        return await preparePlan?.call(shaped, transactional, principal) ??
            shaped;
      } on Object catch (error, stackTrace) {
        throw _mapped(error, stackTrace);
      }
    } on BeakException catch (error, stackTrace) {
      _report(error, stackTrace);
      // The transaction has not dispatched the prepared graph. Persist a
      // definite rejection so the client can edit instead of treating it as an
      // ambiguous network write and locking its draft for recovery.
      throw _Rollback(_rejected(plan, error, BeakSaveMode.atomic));
    }
  }
  // --8<-- [end:prepareGraph]

  Future<BeakSavePlan> _prepareBehavior(
    BeakSavePlan plan,
    WormDataSource transactional,
    BeakPrincipal? principal,
  ) async {
    if (plan.action == null &&
        registry.all.every((model) => model.behavior.isEmpty)) {
      return plan;
    }
    if (plan.operations.isEmpty) {
      throw const BeakValidationException(
        'A command needs a root update operation.',
      );
    }
    // Only the records the request names need an explicit read check. The
    // graph also loads relationship parents and children to evaluate their
    // behavior; checking those against the caller's table permissions would
    // refuse a legitimate order edit because the caller cannot list every
    // customer account it points at.
    final requestRefs = {
      for (final operation in plan.operations) ...[
        operation.target,
        ?operation.owner,
        ?operation.related,
      ],
    };
    final graph = await BeakCandidateGraph.open(
      plan: plan,
      source: transactional,
      registry: registry,
      authorizeRead: (ref) async {
        if (requestRefs.contains(ref)) {
          await transactional.authorizeRead?.call(ref);
        }
      },
    );
    for (final operation in plan.operations.where(
      (op) =>
          op.kind == BeakSaveOperationKind.attach ||
          op.kind == BeakSaveOperationKind.detach,
    )) {
      final node = await graph.load(operation.target);
      if (node.initial != null &&
          !(node.model.behavior.editableWhen?.call(node.initial!) ?? true)) {
        throw const BeakValidationException(
          'The relationship is locked by its record workflow.',
        );
      }
    }
    final root = await graph.load(plan.root);
    var arguments = plan.arguments;
    if (plan.action case final commandName?) {
      final action = root.model.behavior.action(commandName);
      if (policy case final BeakActionPolicy actions) {
        _require(
          actions.canExecuteAction(principal, root.model, root.ref.id, action),
          principal,
        );
      }
      if (plan.root.id == null && !action.allowOnCreate) {
        throw const BeakValidationException(
          'Save the record before executing this action.',
        );
      }
      final original =
          root.initial ??
          root.model.behavior.initialize(
            const BeakValidation().applyDefaults(
              root.model,
              const BeakRecord(values: {}),
            ),
          );
      if (!action.isAvailable(original)) {
        throw const BeakValidationException(
          'This action is unavailable in the current state.',
        );
      }
      if (!plan.operations.any(
        (op) =>
            op.target == plan.root &&
            (op.kind == BeakSaveOperationKind.update ||
                (action.allowOnCreate &&
                    op.kind == BeakSaveOperationKind.create)),
      )) {
        throw const BeakValidationException(
          'A command needs a root update operation.',
        );
      }
      if (action.inputModel case final input?) {
        if (arguments.relations.isNotEmpty) {
          throw const BeakValidationException(
            'Action relationships are resolved from their selected identities.',
          );
        }
        arguments = const BeakValidation().applyDefaults(input, arguments);
        final authorizer = BeakQueryAuthorizer(
          registry: registry,
          policy: policy,
          principal: principal,
        );
        final relations = <String, List<BeakRecord>>{};
        for (final load in [
          for (final rule in input.validationRules) ...rule.relationLoads,
        ]) {
          final relation = input.relationshipByKey(load.relationKey);
          if (relation is! BeakBelongsTo) {
            throw const BeakConfigurationException(
              'Action inputs support belongs-to relationship constraints.',
            );
          }
          final id = arguments[relation.foreignKey]?.raw;
          if (id == null) {
            relations[relation.key] = [];
            continue;
          }
          final target = registry.byTableOrThrow(relation.relatedTable);
          final page = await transactional.query(
            authorizer.authorizeQuery(
              target.query(
                filter: BeakFieldFilter(
                  column: target.primaryKey,
                  operator: BeakOperator.eq,
                  value: BeakValue.of(id),
                ),
                relationLoads: load.nested,
                pagination: const BeakPagination(perPage: 1),
              ),
            ),
          );
          relations[relation.key] = page.items;
        }
        arguments = BeakRecord(values: arguments.values, relations: relations);
        _validation.validate(input, arguments, isCreate: true);
        final report = await const BeakAsyncValidation().validate(
          input,
          arguments,
          registry: registry,
          query: (spec) => transactional.query(authorizer.authorizeQuery(spec)),
        );
        if (report.fieldErrors.isNotEmpty) {
          throw BeakValidationException(
            'Invalid action inputs.',
            fieldErrors: report.fieldErrors,
          );
        }
      } else if (arguments.values.isNotEmpty ||
          arguments.relations.isNotEmpty) {
        throw const BeakValidationException(
          'This action does not accept inputs.',
        );
      }
    } else if (arguments.values.isNotEmpty || arguments.relations.isNotEmpty) {
      throw const BeakValidationException(
        'Action inputs require a named action.',
      );
    }
    final scheduled = {
      for (final node in graph.nodes.where((node) => node.changed))
        node.ref: node,
    };
    var discovered = scheduled.values.toList();
    while (discovered.isNotEmpty) {
      final previous = discovered;
      discovered = [];
      final refs = await _validationParents(
        previous.map((node) => node.ref).where((ref) => ref.id != null),
        transactional,
      );
      for (final node in previous) {
        refs.addAll((await graph.parents(node)).map((parent) => parent.ref));
      }
      for (final ref in refs) {
        if (scheduled.containsKey(ref)) continue;
        final node = await graph.load(ref);
        if (!node.model.behavior.isEmpty) {
          scheduled[ref] = node;
          discovered.add(node);
        }
      }
    }
    final evaluating = <BeakRecordRef>{};
    final evaluated = <BeakRecordRef>{};
    Future<void> evaluate(BeakCandidateNode node) async {
      if (evaluated.contains(node.ref)) return;
      if (!evaluating.add(node.ref)) {
        throw const BeakConfigurationException(
          'A value dependency cycle crosses related records.',
        );
      }
      for (final owner
          in node.materiallyChanged()
              ? await graph.owners(node)
              : <BeakCandidateNode>[]) {
        if (owner.initial != null &&
            !(owner.model.behavior.editableWhen?.call(owner.initial!) ??
                true)) {
          throw const BeakValidationException(
            'The owning record is locked by its workflow.',
          );
        }
      }
      final behavior = node.model.behavior;
      if (behavior.isEmpty) {
        evaluating.remove(node.ref);
        evaluated.add(node.ref);
        return;
      }
      if (node.deleted) {
        if (node.initial != null &&
            !(behavior.deletableWhen?.call(node.initial!) ?? true)) {
          throw const BeakValidationException(
            'This record cannot be deleted in its current state.',
          );
        }
        evaluating.remove(node.ref);
        evaluated.add(node.ref);
        return;
      }
      final command = node.ref == plan.root ? plan.action : null;
      final fields = [
        for (final value in behavior.values) ...value.dependencies,
        if (command != null)
          for (final value in behavior.action(command).values)
            ...value.dependencies,
      ];
      for (final dependency in await graph.dependencies(node, fields)) {
        if (scheduled.containsKey(dependency.ref)) await evaluate(dependency);
      }
      var record = await graph.materialize(node, fields: fields);
      if (node.initial == null) {
        record = const BeakValidation().applyDefaults(node.model, record);
      }
      final initial = await graph.materializeInitial(node, fields: fields);
      final baseline =
          initial ??
          behavior.initialize(
            const BeakValidation().applyDefaults(
              node.model,
              const BeakRecord(values: {}),
            ),
          );
      behavior.validateEdits(
        record,
        initial: baseline,
        actionName: command,
        isCreate: node.initial == null,
      );
      final submitted = {
        for (final operation in plan.operations.where(
          (op) => op.target == node.ref,
        )) ...{...operation.values.values.keys, ...operation.references.keys},
      };
      if (initial == null) record = behavior.initialize(record);
      // A suggested foreign key can reveal another dependency (customer ->
      // default profile -> delivery location). Rehydrate between passes so the
      // next calculation reads the selected candidate, not its old relation.
      for (var pass = 0; ; pass++) {
        final calculated = behavior.apply(
          record,
          initial: initial,
          overriddenFields: submitted,
        );
        graph.patch(node, calculated);
        if (calculated.values.length == record.values.length &&
            calculated.values.entries.every(
              (entry) => entry.value == record[entry.key],
            )) {
          record = calculated;
          break;
        }
        if (pass > behavior.values.length) {
          throw const BeakConfigurationException(
            'Model values did not stabilize after resolving relationships.',
          );
        }
        for (final dependency in await graph.dependencies(node, fields)) {
          if (scheduled.containsKey(dependency.ref)) await evaluate(dependency);
        }
        record = await graph.materialize(node, fields: fields);
      }
      if (command != null) {
        graph.patch(
          node,
          behavior.apply(
            record,
            initial: initial,
            overriddenFields: submitted,
            action: command,
            arguments: arguments,
          ),
        );
      }
      evaluating.remove(node.ref);
      evaluated.add(node.ref);
    }

    for (final node in scheduled.values.toList()) {
      await evaluate(node);
    }
    return graph.build();
  }

  void _validatePreparedPlan(BeakSavePlan original, BeakSavePlan prepared) {
    if (original.action != prepared.action ||
        original.arguments != prepared.arguments ||
        original.saveId != prepared.saveId ||
        jsonEncode(original.root.toJson()) !=
            jsonEncode(prepared.root.toJson())) {
      throw const BeakConfigurationException(
        'Graph preparation must retain the save identity and root.',
      );
    }
    for (final operation in original.operations) {
      final matches = prepared.operations.where(
        (item) => item.id == operation.id,
      );
      if (matches.length != 1 ||
          matches.single.kind != operation.kind ||
          jsonEncode(matches.single.target.toJson()) !=
              jsonEncode(operation.target.toJson())) {
        throw const BeakConfigurationException(
          'Graph preparation must retain each original operation identity and kind.',
        );
      }
    }
    prepared.orderedOperations(registry);
  }
}
