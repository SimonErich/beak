part of '../beak_form_session.dart';

/// Loading of a session: the relation loads its layouts need, hydration of
/// selected related records, and the access capabilities of every draft.
extension _SessionLoading on BeakFormSession {
  List<BeakRelationLoad> _loadsFor(BeakFormNode node) => switch (node) {
    BeakTab(:final badge, :final children) => [
      ...beakWithFieldLoads(BeakQuerySpec(table: model.table), [
        ...?badge?.dependencies,
      ]).relationLoads,
      for (final child in children) ..._loadsFor(child),
    ],
    BeakCard(:final headerSubtitle, :final headerTrailing, :final children) => [
      ...beakWithFieldLoads(BeakQuerySpec(table: model.table), [
        ...?headerSubtitle?.dependencies,
        ...?headerTrailing?.dependencies,
      ]).relationLoads,
      for (final child in children) ..._loadsFor(child),
    ],
    BeakFormSummary(source: final source?, :final lines) => [
      BeakRelationLoad(
        source.key,
        nested: beakWithFieldLoads(BeakQuerySpec(table: source.target.table), [
          for (final line in lines) ...line.dependencies,
        ]).relationLoads,
      ),
    ],
    BeakFormSummary(:final lines) => beakWithFieldLoads(
      BeakQuerySpec(
        table:
            lines
                .expand((line) => line.dependencies)
                .firstOrNull
                ?.model
                .table ??
            model.table,
      ),
      [for (final line in lines) ...line.dependencies],
    ).relationLoads,
    BeakInput<Object>(:final dependencies) ||
    BeakCalculated(:final dependencies) ||
    BeakFormNotice(:final dependencies) ||
    BeakFormCapacity(:final dependencies) ||
    BeakFormMetrics(:final dependencies) => beakWithFieldLoads(
      BeakQuerySpec(
        table: dependencies.firstOrNull?.model.table ?? model.table,
      ),
      dependencies,
    ).relationLoads,
    BeakFormWidget(:final relationLoads) => relationLoads,
    BeakFormLinks(:final links) => beakWithFieldLoads(
      BeakQuerySpec(table: model.table),
      [for (final link in links) ...link.destination.dependencies],
    ).relationLoads,
    BeakFormProgress<Enum>(:final field, :final dependencies) =>
      beakWithFieldLoads(
        BeakQuerySpec(table: field.model.table),
        dependencies,
      ).relationLoads,
    BeakFormTimeline(
      :final field,
      :final title,
      :final time,
      :final description,
      :final actor,
      :final messageIdentity,
    ) =>
      [
        BeakRelationLoad(
          field.key,
          nested: beakWithFieldLoads(BeakQuerySpec(table: field.target.table), [
            title,
            time,
            ?description,
            ...?actor?.dependencies,
            ...?messageIdentity?.fields,
          ]).relationLoads,
        ),
      ],
    BeakFormTemplate(:final template) => beakWithFieldLoads(
      BeakQuerySpec(
        table: template.fields.firstOrNull?.model.table ?? model.table,
      ),
      template.fields,
    ).relationLoads,
    BeakFormPlaceholder(template: final template?) => beakWithFieldLoads(
      BeakQuerySpec(table: model.table),
      template.fields,
    ).relationLoads,
    BeakRelationInput(
      :final field,
      :final template,
      :final dependencies,
      :final selectionSummary,
    ) =>
      [
        if (selectionSummary != null) ..._loadsFor(selectionSummary),
        ...beakWithFieldLoads(
          BeakQuerySpec(table: field.model.table),
          dependencies,
        ).relationLoads,
        BeakRelationLoad(
          field.key,
          nested: beakWithFieldLoads(
            BeakQuerySpec(table: field.target.table),
            template?.fields ?? const [],
          ).relationLoads,
        ),
      ],
    BeakRelationTable(
      :final field,
      :final rowLayout,
      :final rowTemplate,
      :final catalog,
    ) =>
      [
        if (catalog != null) ...[
          ...beakWithFieldLoads(
            BeakQuerySpec(table: field.model.table),
            catalog.dependencies,
          ).relationLoads,
          if (catalog.notice != null) ..._loadsFor(catalog.notice!),
        ],
        BeakRelationLoad(
          field.key,
          nested: _mergeDraftLoads(
            _loadsFor(rowLayout),
            _mergeDraftLoads(
              field.target.behavior.relationLoads,
              beakWithFieldLoads(
                BeakQuerySpec(table: field.target.table),
                rowTemplate?.fields ?? const [],
              ).relationLoads,
            ),
          ),
        ),
      ],
    BeakWizardStep(:final children, :final dependencies) => [
      ...beakWithFieldLoads(
        BeakQuerySpec(table: model.table),
        dependencies,
      ).relationLoads,
      for (final child in children) ..._loadsFor(child),
    ],
    BeakSection(:final children, :final trailing) => [
      if (trailing != null)
        ...beakWithFieldLoads(
          BeakQuerySpec(table: model.table),
          trailing.dependencies,
        ).relationLoads,
      for (final child in children) ..._loadsFor(child),
    ],
    BeakFormLayout(:final children) => [
      for (final child in children) ..._loadsFor(child),
    ],
    _ => const [],
  };

  Future<void> _hydrateSelections(
    BeakDraftRecord draft,
    int loadVersion,
  ) async {
    for (final input
        in draft._placements
            .map((placement) => placement.node)
            .whereType<BeakRelationInput>()) {
      final relation = input.field.relation;
      if (relation is! BeakBelongsTo) {
        continue;
      }
      final id = draft.snapshot[relation.foreignKey]?.raw;
      if (id == null) continue;
      final draftVersion = _changeVersion;
      final includes = draft._options(input).relationLoads;
      if (draft._selected.containsKey(input.field.key) && includes.isEmpty) {
        continue;
      }
      final BeakResult<BeakRecord> result;
      if (includes.isEmpty) {
        result = await repository.getOne(input.field.target.table, id);
      } else {
        final queried = await repository.query(
          BeakQuerySpec(
            table: input.field.target.table,
            filter: BeakFieldFilter(
              column: input.field.target.primaryKey,
              operator: BeakOperator.eq,
              value: BeakValue.of(id),
            ),
            relationLoads: includes,
            pagination: const BeakPagination(perPage: 1),
          ),
        );
        result = switch (queried) {
          BeakOk(:final value) when value.items.isNotEmpty => BeakOk(
            value.items.first,
          ),
          BeakOk() => BeakErr(
            BeakNotFoundException(strings().formRelatedRecordGone),
          ),
          BeakErr(:final error) => BeakErr(error),
        };
      }
      if (_disposed || loadVersion != _loadVersion) return;
      if (draftVersion != _changeVersion) continue;
      switch (result) {
        case BeakOk(:final value):
          draft._selected[input.field.key] = value;
        case BeakErr(:final error):
          draft.optionErrors[input.field.key] = error;
      }
    }
    for (final row in draft._rows.values.expand((rows) => rows)) {
      await _hydrateSelections(row, loadVersion);
    }
  }

  void _queueCapabilities(BeakDraftRecord draft) {
    if (repository.dataSource is! BeakCapabilityDataSource) return;
    draft._capabilities = const BeakAccessCapabilities(
      readableFields: {},
      writableFields: {},
      executableActions: {},
    );
    unawaited(_loadDraftCapabilities(draft));
  }

  Future<void> _loadDraftCapabilities(BeakDraftRecord draft) async {
    if (draft._capabilityRequest case final Future<void> active) {
      return active;
    }
    final source = repository.dataSource;
    if (source case final BeakCapabilityDataSource capable) {
      Future<BeakResult<BeakAccessCapabilities>> fetch() => repository.run(
        () => capable.capabilities(draft.model.table, id: draft.id),
      );
      final request = draft.id == null
          ? _createCapabilities.putIfAbsent(draft.model.table, fetch)
          : fetch();
      final apply = request.then((result) {
        if (_disposed || draft._disposed) return;
        switch (result) {
          case BeakOk(:final value):
            draft._capabilities = value;
          case BeakErr(:final error):
            draft._capabilities = const BeakAccessCapabilities(
              readableFields: {},
              writableFields: {},
              executableActions: {},
            );
            _error.value = error;
        }
      });
      draft._capabilityRequest = apply;
      await apply;
      draft._capabilityRequest = null;
      _notify();
    }
  }

  Future<void> _loadCapabilities() async {
    // Permissions remain record-specific. Bound parallel reads so an owned
    // collection does not serialize one network round trip per child.
    final drafts = _allDrafts().toList();
    const concurrency = 4;
    for (var offset = 0; offset < drafts.length; offset += concurrency) {
      if (_disposed) return;
      await Future.wait(
        drafts.skip(offset).take(concurrency).map(_loadDraftCapabilities),
      );
    }
  }

  void _scheduleLoadedPreflights() {
    if (!_loaded) return;
    // Prefill can notify controllers before later batches of record-specific
    // permissions arrive. Validate only after the entire loaded graph is ready.
    for (final draft in _allDrafts()) {
      draft._schedulePreflight();
    }
  }
}
