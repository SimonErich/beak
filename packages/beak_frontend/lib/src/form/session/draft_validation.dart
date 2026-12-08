part of '../beak_form_session.dart';

/// Validation of a draft: the debounced authoritative preflight of unique
/// columns and asynchronous record rules, and the full pass behind
/// [BeakDraftRecord.validate].
extension _DraftValidation on BeakDraftRecord {
  Set<String> get _remoteKeys => {
    for (final column in model.columns)
      if (column.unique) column.key,
    for (final rule in model.validationRules.whereType<BeakAsyncRecordRule>())
      for (final field in rule.fields) field.key,
  };

  void _schedulePreflight() {
    _preflightVersion++;
    _preflightTimer?.cancel();
    _preflightTimer = null;
    if (session.loading.value ||
        _remoteKeys.isEmpty ||
        session.repository.dataSource is! BeakValidationDataSource ||
        session.submitting.value) {
      return;
    }
    final version = _preflightVersion;
    _preflightTimer = Timer(const Duration(milliseconds: 350), () {
      _preflightTimer = null;
      _preflight(version);
    });
  }

  Future<BeakResult<BeakValidationReport>> _checkRemote(
    BeakValidationDataSource source,
  ) {
    final request = BeakValidationRequest.forModel(
      model,
      BeakRecord(values: buildRecord().values, relations: snapshot.relations),
      recordId: id,
    );
    final signature = jsonEncode(request.toJson());
    if (_remoteSignature == signature && _remoteRequest != null) {
      return _remoteRequest!;
    }
    final task = session.repository.run(() => source.validateRecord(request));
    _remoteSignature = signature;
    _remoteRequest = task;
    session._notify();
    unawaited(
      task.whenComplete(() {
        if (_disposed) return;
        if (identical(_remoteRequest, task)) {
          _remoteRequest = null;
          session._notify();
        }
      }),
    );
    return task;
  }

  Future<void> _preflight(int version) async {
    await _capabilityRequest;
    if (_disposed ||
        version != _preflightVersion ||
        session.loading.value ||
        session.hasUnknown) {
      return;
    }
    final source = session.repository.dataSource;
    if (source case final BeakValidationDataSource validationSource) {
      final keys = _remoteKeys
          .difference(_deferredReferenceKeys)
          .where(
            (key) =>
                _capabilities.canWrite(key) &&
                model.behavior.canEdit(key, _initial, isCreate: id == null),
          )
          .toSet();
      if (keys.isEmpty) return;
      final result = await _checkRemote(validationSource);
      if (_disposed ||
          version != _preflightVersion ||
          session.submitting.value) {
        return;
      }
      for (final key in _remoteErrorKeys) {
        errors.remove(key);
      }
      _remoteErrorKeys.clear();
      switch (result) {
        case BeakOk(:final value):
          for (final entry in value.fieldErrors.entries) {
            if (keys.contains(entry.key)) {
              errors[entry.key] = entry.value;
              _remoteErrorKeys.add(entry.key);
            }
          }
        case BeakErr(:final error):
          if (keys.firstOrNull case final String key) {
            errors[key] = [error.message];
            _remoteErrorKeys.add(key);
          }
      }
      session._notify();
    }
  }

  bool _canValidate(BeakFormNode node) {
    if (node is BeakRelationTable && node.readOnly) return false;
    final field = _placementField(node);
    if (field != null &&
        (!_capabilities.canWrite(field.key) ||
            !model.behavior.canEdit(
              field.key,
              _initial,
              isCreate: id == null,
            ))) {
      return false;
    }
    if (field case BeakToOneField(relation: BeakBelongsTo(:final foreignKey))) {
      return _capabilities.canWrite(foreignKey);
    }
    return true;
  }

  Future<bool> _validatePlacements({Set<BeakFormNode>? only}) async {
    await _capabilityRequest;
    while (!_disposed && _selectionHydrations.isNotEmpty) {
      final pending = _selectionHydrations.values.toList();
      await Future.wait(pending);
      // A user selection can supersede an in-flight request without scheduling
      // another. Remove completed stale entries without touching newer loads.
      _selectionHydrations.removeWhere((_, future) => pending.contains(future));
    }
    if (_disposed) return false;
    _preflightTimer?.cancel();
    _preflightTimer = null;
    final version = ++_validationVersion;
    final draftVersion = session._changeVersion;
    final strings = session.strings();
    final next = <String, List<String>>{};
    for (final placement in _placements) {
      final node = placement.node;
      if (only != null && !only.contains(node)) continue;
      if (!placement.visible(BeakFormReader(this)) ||
          !visible(node) ||
          !_canValidate(node)) {
        continue;
      }
      switch (node) {
        case BeakInput<Object>():
          if (_linkedReferences.containsKey(node.field.key)) continue;
          final messages = [
            if (controller.inputErrors[node.field.key] case final String error)
              error,
            ...await node.errors(BeakFormReader(this)),
          ];
          if (messages.isNotEmpty) next[node.field.key] = messages;
        case BeakRelationInput(:final field, :final validate):
          final value = read(field);
          final backingRules = switch (field.relation) {
            BeakBelongsTo(:final foreignKey) =>
              model.columnByKey(foreignKey)?.rules ?? const <BeakRule>[],
            _ => const <BeakRule>[],
          };
          final rules = [
            if (field.isRequired) const BeakRequired(),
            ...backingRules,
            ...validate,
          ];
          final translate = session.validateRule;
          final messages = [
            for (final rule in rules)
              if ((translate == null
                      ? rule.validate(value)
                      : translate(rule, value))
                  case final String message)
                message,
          ];
          if (value != null) {
            final reason = node.disabledReason?.call(
              value,
              BeakFormReader(this),
            );
            if (reason != null) messages.add(reason);
          }
          if (messages.isNotEmpty) next[field.key] = messages;
          if (_createdSelections[field.key] case final BeakDraftRecord child) {
            if (!await child.validate()) {
              next[field.key] = [strings.formCompleteNewRelated];
            }
            for (final rule in _eligibility(node)) {
              for (final match in rule.matching) {
                final expected = match.source.path.isEmpty
                    ? _draftForForeignKey(match.source.key)
                    : null;
                final linked = child._linkedReferences[match.target.key];
                if (linked != null && !identical(linked, expected)) {
                  next[field.key] = [strings.formSelectForPrerequisites];
                }
              }
            }
          } else if (field.relation case BeakBelongsTo(
            :final foreignKey,
          ) when _linkedReferences.containsKey(foreignKey)) {
            if (!session._allDrafts().contains(_linkedReferences[foreignKey])) {
              next[field.key] = [strings.formRelatedDraftGone];
            }
          } else if (value != null) {
            final check = await session.repository.query(
              _options(node).withFilter(
                BeakFieldFilter(
                  column: field.target.primaryKey,
                  operator: BeakOperator.eq,
                  value: BeakValue.of(field.target.primaryKeyOf(value)),
                ),
              ),
            );
            switch (check) {
              case BeakErr(:final error):
                next[field.key] = [error.message];
              case BeakOk(:final value) when value.items.isEmpty:
                next[field.key] = [strings.formSelectionUnavailable];
              default:
                break;
            }
          }
        case BeakRelationTable(:final field, :final minRows):
          final visibleRows = rows(field);
          if (visibleRows.length < minRows) {
            next[field.key] = [strings.formMinRows(minRows)];
          }
          for (final row in visibleRows) {
            if (!await row.validate()) {
              next[field.key] = [strings.formCompleteRows];
            }
          }
        default:
          break;
      }
    }
    final visibleKeys = <String>{
      for (final placement in _placements)
        if ((only == null || only.contains(placement.node)) &&
            placement.visible(BeakFormReader(this)) &&
            visible(placement.node) &&
            _canValidate(placement.node))
          ...switch (placement.node) {
            BeakInput<Object>(:final field) => [field.key],
            BeakRelationInput(:final field) => [field.key],
            BeakRelationTable(:final field) => [field.key],
            _ => <String>[],
          },
    };
    void merge(Map<String, List<String>> messages) {
      for (final entry in messages.entries) {
        final key = entry.key.split('.').first;
        if (visibleKeys.contains(key) &&
            !_deferredReferenceKeys.contains(key)) {
          next[key] = {...?next[key], ...entry.value}.toList(growable: false);
        }
      }
    }

    for (final rule in model.validationRules) {
      merge(rule.validate(snapshot));
    }
    final source = session.repository.dataSource;
    final needsRemote =
        model.columns.any(
          (column) => column.unique && visibleKeys.contains(column.key),
        ) ||
        model.validationRules.whereType<BeakAsyncRecordRule>().any(
          (rule) => rule.fields.any((field) => visibleKeys.contains(field.key)),
        );
    if ((next.isEmpty && needsRemote, source) case (
      true,
      final BeakValidationDataSource validator,
    )) {
      final result = await _checkRemote(validator);
      if (!_disposed) {
        switch (result) {
          case BeakOk(:final value):
            merge(value.fieldErrors);
          case BeakErr(:final error):
            if (visibleKeys.firstOrNull case final String key) {
              next[key] = [error.message];
            }
        }
      }
    }
    if (_disposed || version != _validationVersion) return false;
    if (draftVersion != session._changeVersion) return validate(only: only);
    if (only == null) {
      errors.clear();
    } else {
      for (final node in only) {
        switch (node) {
          case BeakInput<Object>(:final field):
            errors.remove(field.key);
          case BeakRelationInput(:final field):
            errors.remove(field.key);
          case BeakRelationTable(:final field):
            errors.remove(field.key);
          default:
            break;
        }
      }
    }
    errors.addAll(next);
    session._notify();
    return next.isEmpty;
  }
}
