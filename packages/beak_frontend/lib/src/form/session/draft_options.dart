part of '../beak_form_session.dart';

/// Relation option queries of a draft: the declared option query narrowed by
/// the model's eligibility rules, searches through it, and the hydration and
/// re-checking of a selected record whenever that query changes.
extension _DraftOptions on BeakDraftRecord {
  void _invalidateOptions(String key) {
    _optionRevision++;
    _optionRevisions[key] = (_optionRevisions[key] ?? 0) + 1;
  }

  Iterable<BeakExists<Object>> _eligibility(BeakRelationInput input) sync* {
    final relation = input.field.relation;
    if (relation is! BeakBelongsTo) return;
    for (final rule in model.validationRules.whereType<BeakExists<Object>>()) {
      if (rule.field.key == relation.foreignKey &&
          rule.target.model.table == input.field.target.table &&
          rule.target.key == input.field.target.primaryKey.key) {
        yield rule;
      }
    }
  }

  BeakQuerySpec _options(BeakRelationInput input) {
    final configured = input.options?.call(BeakFormReader(this));
    var query = beakWithFieldLoads(
      configured?.query ?? input.field.options().query,
      input.template?.fields ?? const [],
    );
    if (query.table != input.field.target.table) {
      throw BeakConfigurationException(
        'Options for ${input.field.key} must query ${input.field.target.table}.',
      );
    }
    for (final rule in _eligibility(input)) {
      if (rule.where case final BeakFilter filter) {
        query = query.withFilter(filter);
      }
      for (final match in rule.matching) {
        query = query.withFilter(match.target.eq(read(match.source)));
      }
    }
    final nested = [
      for (final load in [
        ...model.behavior.relationLoads,
        ...session._loadsFor(layout),
      ])
        if (load.relationKey == input.field.key) ...load.nested,
    ];
    return query.copyWith(
      relationLoads: _mergeDraftLoads(query.relationLoads, nested),
    );
  }

  List<String> _optionSearchSources(
    BeakToOneField field,
    List<BeakScalarField<Object>> configured,
    BeakRecordTemplate? template,
    BeakQuerySpec query,
  ) {
    final sources = configured.isNotEmpty
        ? configured
        : [
            for (final source
                in template?.fields ?? const <BeakFieldRef<Object>>[])
              if (source is BeakScalarField<Object> && source.column.searchable)
                source,
          ];
    if (sources.any((source) => source.model.table != field.target.table)) {
      throw const BeakConfigurationException(
        'Search sources must be rooted at the option model.',
      );
    }
    return {
      if (configured.isEmpty) ...?query.search?.columnKeys,
      if (configured.isEmpty) ...field.relation.effectiveSearchColumnKeys,
      for (final source in sources) source.qualifiedKey,
    }.toList();
  }

  Future<BeakResult<List<BeakRecord>>> _search(
    BeakRelationInput input,
    String term,
  ) async {
    final key = input.field.key;
    final version = (_requestVersions[key] ?? 0) + 1;
    _requestVersions[key] = version;
    final base = _options(input);
    final codeField = input.codeField;
    if (input.presentation == BeakRelationPresentation.code &&
        (codeField == null ||
            codeField.model.table != input.field.target.table ||
            codeField.path.isNotEmpty)) {
      throw const BeakConfigurationException(
        'Code lookups require a string field rooted at the option model.',
      );
    }
    final columns = _optionSearchSources(
      input.field,
      input.searchSources,
      input.template,
      base,
    );
    final query = input.presentation == BeakRelationPresentation.code
        ? base
              .withFilter(
                codeField!.eq(
                  input.normalizeCode?.call(term.trim()) ?? term.trim(),
                ),
              )
              .paginate(page: 1, perPage: 2)
        : term.trim().isEmpty
        ? base
        : base.replacingSearch(BeakSearch(term.trim(), columns));
    final result = await session.repository.query(query);
    if (_disposed || version != _requestVersions[key]) return const BeakOk([]);
    switch (result) {
      case BeakOk(:final value):
        optionErrors.remove(key);
        if (input.field.relation case BeakBelongsTo(
          :final foreignKey,
        ) when !_selected.containsKey(key)) {
          final desiredId = snapshot[foreignKey]?.raw;
          final match = value.items
              .where(
                (record) =>
                    input.field.target.primaryKeyOf(record) == desiredId,
              )
              .firstOrNull;
          if (match != null) {
            _selected[key] = match;
            session._changed();
          }
          if (desiredId == null &&
              term.trim().isEmpty &&
              input.selectDefaultOption) {
            final owner = BeakFormReader(this);
            final preferred = value.items
                .where(
                  (record) =>
                      input.disabledReason?.call(record, owner) == null &&
                      (input.defaultOptionMatch?.call(record, owner) ??
                          (input.defaultOption != null &&
                              input.field.target.primaryKeyOf(record) ==
                                  input.field.target.primaryKeyOf(
                                    read(input.defaultOption!) ??
                                        const BeakRecord(values: {}),
                                  ))),
                )
                .firstOrNull;
            if (preferred != null) select(input.field, preferred);
          }
        }
        session._notify();
        return BeakOk(value.items);
      case BeakErr(:final error):
        optionErrors[key] = error;
        session._notify();
        return BeakErr(error);
    }
  }

  void _refreshOptions() {
    for (final input
        in _placements.map((p) => p.node).whereType<BeakRelationInput>()) {
      final spec = _options(input);
      final previous = _optionSpecs[input.field.key];
      _optionSpecs[input.field.key] = spec;
      final relation = input.field.relation;
      if (relation is BeakBelongsTo &&
          !_createdSelections.containsKey(input.field.key)) {
        final selected = _selected[input.field.key];
        final desiredId = snapshot[relation.foreignKey]?.raw;
        if (desiredId !=
            (selected == null
                ? null
                : input.field.target.primaryKeyOf(selected))) {
          _selected.remove(input.field.key);
          if (desiredId != null &&
              _hydrationAttempts[input.field.key] != (desiredId, spec)) {
            _hydrationAttempts[input.field.key] = (desiredId, spec);
            final request = _hydrateBinding(input, relation, spec, desiredId);
            _selectionHydrations[input.field.key] = request;
            unawaited(request);
          }
        }
      }
      if (previous != null && previous != spec) {
        _invalidateOptions(input.field.key);
        _requestVersions[input.field.key] =
            (_requestVersions[input.field.key] ?? 0) + 1;
        if (_selected.containsKey(input.field.key)) {
          unawaited(_checkSelection(input, spec));
        }
      }
    }
  }

  Future<void> _hydrateBinding(
    BeakRelationInput input,
    BeakBelongsTo relation,
    BeakQuerySpec spec,
    Object id,
  ) async {
    final key = input.field.key;
    final version = (_selectionVersions[key] ?? 0) + 1;
    _selectionVersions[key] = version;
    final result = await session.repository.query(
      spec.withFilter(
        BeakFieldFilter(
          column: input.field.target.primaryKey,
          operator: BeakOperator.eq,
          value: BeakValue.of(id),
        ),
      ),
    );
    if (_disposed || version != _selectionVersions[key]) return;
    unawaited(_selectionHydrations.remove(key));
    if (snapshot[relation.foreignKey]?.raw != id || _optionSpecs[key] != spec) {
      return;
    }
    switch (result) {
      case BeakOk(:final value) when value.items.isNotEmpty:
        _selected[key] = value.items.first;
        optionErrors.remove(key);
        session._changed();
      case BeakOk():
        optionErrors[key] = BeakNotFoundException(
          session.strings().formSelectedUnavailable,
        );
        session._notify();
      case BeakErr(:final error):
        optionErrors[key] = error;
        session._notify();
    }
  }

  Future<void> _checkSelection(
    BeakRelationInput input,
    BeakQuerySpec spec,
  ) async {
    final record = _selected[input.field.key];
    if (record == null) return;
    if (missingPrerequisites(input).isNotEmpty) {
      select(input.field, null);
      return;
    }
    final selectedId = input.field.target.primaryKeyOf(record);
    final requestVersion = (_selectionVersions[input.field.key] ?? 0) + 1;
    _selectionVersions[input.field.key] = requestVersion;
    final result = await session.repository.query(
      spec.withFilter(
        BeakFieldFilter(
          column: input.field.target.primaryKey,
          operator: BeakOperator.eq,
          value: BeakValue.of(selectedId),
        ),
      ),
    );
    if (_disposed ||
        requestVersion != _selectionVersions[input.field.key] ||
        _optionSpecs[input.field.key] != spec ||
        !identical(_selected[input.field.key], record)) {
      return;
    }
    switch (result) {
      case BeakOk(:final value) when value.items.isEmpty:
        select(input.field, null);
      case BeakErr(:final error):
        optionErrors[input.field.key] = error;
        session._notify();
      case BeakOk(:final value):
        _selected[input.field.key] = value.items.first;
        optionErrors.remove(input.field.key);
        session._changed();
    }
  }
}
