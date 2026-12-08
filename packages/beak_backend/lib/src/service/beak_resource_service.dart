import 'dart:async';

import 'package:beak_core/beak_core.dart';

import '../common/uuid_v4.dart';
import 'beak_restore.dart';
import '../common/beak_revision_timestamp.dart';
import 'beak_scope_match.dart';
import 'validation_service.dart';

/// The per-model logic layer between the generated handlers and the data
/// source: validation, create-time defaults (minted uuid ids, timestamps),
/// and relation-kind gating — handlers stay parse-and-route thin.
///
/// Internal to `beak_backend`: `beakApiRouter` builds one per registered
/// model, and the graph commit service one per table a commit writes, so both
/// write paths share one set of defaults. Omitting a string primary key lets
/// the service mint a uuid, and it stamps `created_at`/`updated_at` when the
/// model declares them.
final class BeakResourceService {
  /// Creates the service for [model] over [dataSource].
  ///
  /// [now] and [generateId] inject the clock and id mint so tests can pin the
  /// stamped timestamps and minted primary keys; both default to real
  /// implementations ([DateTime.now] and a v4 uuid generator).
  BeakResourceService(
    this.model,
    this.dataSource, {
    this.deferRecordRules = false,
    this.registry,
    DateTime Function()? now,
    String Function()? generateId,
  }) : _now = now ?? DateTime.now,
       _generateId = generateId ?? generateUuidV4;

  /// The model this service exposes.
  final BeakModel model;

  /// The source the service reads and writes through.
  final BeakDataSource dataSource;

  /// Graph operations defer cross-record checks until all rows exist atomically.
  final bool deferRecordRules;

  /// Optional registry for nonstandard related primary keys.
  final BeakModelRegistry? registry;

  final DateTime Function() _now;
  final String Function() _generateId;

  /// The validation boundary run before every write.
  static const ValidationService _validation = ValidationService();

  /// Validates a complete candidate while preserving partial-update semantics.
  /// The query seam applies caller policy to asynchronous checks and relation loads.
  Future<void> validateCandidate(
    BeakRecord input, {
    Object? recordId,
    BeakFilter? scope,
    BeakValidationQuery? validationQuery,
    bool asynchronousOnly = false,
  }) async {
    final query = validationQuery ?? dataSource.query;
    BeakRecord? initial;
    if (recordId != null &&
        !deferRecordRules &&
        model.validationRules.isNotEmpty) {
      // Model rules are trusted invariants over complete persisted state.
      // Root scope still gates identity; related read filters must not conceal
      // siblings from count, distinct or aggregate constraints.
      final page = await dataSource.query(
        _scopedQuery(
          model.query(
            filter: BeakFieldFilter(
              column: model.primaryKey,
              operator: BeakOperator.eq,
              value: BeakValue.of(recordId),
            ),
            relationLoads: [
              if (!asynchronousOnly)
                for (final rule in model.validationRules) ...rule.relationLoads,
            ],
            pagination: const BeakPagination(perPage: 1),
          ),
          scope,
        ),
      );
      initial = page.items.firstOrNull;
      if (initial == null) {
        throw const BeakNotFoundException('The record no longer exists.');
      }
    } else if (recordId != null && !deferRecordRules) {
      initial = await getOne(recordId, scope: scope);
    }
    _validation.validate(
      model,
      input,
      isCreate: recordId == null && !asynchronousOnly,
      initial: initial,
      includeRecordRules: !deferRecordRules && !asynchronousOnly,
    );
    if (deferRecordRules) return;
    final candidate = BeakRecord(
      values: {...?initial?.values, ...input.values},
      relations: {...?initial?.relations, ...input.relations},
    );
    final report = await const BeakAsyncValidation().validate(
      model,
      candidate,
      recordId: recordId,
      initial: initial,
      query: query,
      registry: registry,
    );
    if (!report.valid) {
      throw BeakValidationException(
        'Validation failed for "${model.table}".',
        fieldErrors: report.fieldErrors,
      );
    }
  }

  // --8<-- [start:serviceQuery]
  /// Runs [spec] against the data source.
  ///
  /// The handler authorizes [spec] first — a row policy's scope is folded
  /// into its filter by `BeakQueryAuthorizer` — so this only checks the
  /// target. Throws a [BeakValidationException] when the spec targets another
  /// table than this service's model.
  Future<BeakPage<BeakRecord>> query(BeakQuerySpec spec) {
    _requireSpecTargets(spec.table, 'Query');
    return dataSource.query(spec);
  }
  // --8<-- [end:serviceQuery]

  /// Computes [spec]'s aggregate against the data source, authorized like
  /// [query].
  ///
  /// Throws a [BeakValidationException] when the spec targets another table
  /// than this service's model.
  Future<num> aggregate(BeakAggregateSpec spec) {
    _requireSpecTargets(spec.table, 'Aggregate');
    return dataSource.aggregate(spec);
  }

  /// Executes a full-population summary through an explicit source capability.
  ///
  /// Throws a [BeakConfigurationException] when the data source cannot
  /// summarise.
  Future<BeakSummaryResult> summary(BeakSummarySpec spec) {
    _requireSpecTargets(spec.table, 'Summary');
    return switch (dataSource) {
      final BeakSummaryDataSource summaries => summaries.summary(spec),
      _ => throw const BeakConfigurationException(
        'This data source does not support summaries.',
      ),
    };
  }

  /// [spec] narrowed by [scope], or [spec] unchanged when there is none.
  static BeakQuerySpec _scopedQuery(BeakQuerySpec spec, BeakFilter? scope) =>
      scope == null
      ? spec
      : spec.replacingFilter(_intersect(spec.filter, scope));

  /// [left] and [right] as one filter, dropping either when it is absent.
  ///
  /// Nesting two ANDs would still be correct, but flattening keeps the SQL —
  /// and anything reading a logged spec — legible.
  static BeakFilter? _intersect(BeakFilter? left, BeakFilter? right) =>
      switch ((left, right)) {
        (null, final BeakFilter? only) ||
        (final BeakFilter? only, null) => only,
        (final BeakFilter a, final BeakFilter b) => BeakAndFilter([
          if (a case final BeakAndFilter and) ...and.filters else a,
          if (b case final BeakAndFilter and) ...and.filters else b,
        ]),
      };

  /// Rejects specs aimed at another table than this service's model — the
  /// one wording every spec-accepting endpoint shares.
  void _requireSpecTargets(String table, String specKind) {
    if (table != model.table) {
      throw BeakValidationException(
        '$specKind spec targets "$table" but this endpoint serves '
        '"${model.table}".',
      );
    }
  }

  /// The record with primary key [id], within [scope].
  ///
  /// A record outside the scope reports as missing rather than forbidden:
  /// telling an unauthorised caller that a record exists is itself a leak,
  /// and "not found" is the honest answer for a row they cannot address.
  ///
  /// Throws a [BeakNotFoundException] when it does not exist.
  Future<BeakRecord> getOne(Object id, {BeakFilter? scope}) async =>
      await _findInScope(id, scope) ??
      (throw BeakNotFoundException(
        'No record of "${model.table}" with id "$id".',
      ));

  /// The record with primary key [id] if [scope] admits it, else `null`.
  Future<BeakRecord?> _findInScope(Object id, BeakFilter? scope) async =>
      scope == null
      ? dataSource.getOne(model.table, id)
      : _scopedLookup(id, scope);

  /// The record with primary key [id] that [scope] admits, read through the
  /// trash when [withTrashed], or `null`.
  Future<BeakRecord?> _scopedLookup(
    Object id,
    BeakFilter scope, {
    bool withTrashed = false,
  }) async {
    final page = await dataSource.query(
      BeakQuerySpec(
        table: model.table,
        filter: _intersect(
          BeakFieldFilter.forKey(
            model.primaryKey.key,
            BeakOperator.eq,
            BeakValue.of(id),
          ),
          scope,
        ),
        pagination: const BeakPagination(perPage: 1),
        withTrashed: withTrashed,
      ),
    );
    return page.items.firstOrNull;
  }

  /// Validates and stores [input], minting a uuid primary key (for
  /// string-keyed models) and stamping `created_at`/`updated_at` when the
  /// model declares them and the caller did not.
  ///
  /// A [scope] the new record does not satisfy is refused with a
  /// [BeakAuthorizationException], before validation: a caller cannot plant a
  /// row in a slice of the table it may not touch.
  ///
  /// A model with a [BeakAdmission.restoreKey] does not insert a second row
  /// for a key it already holds in the trash: the soft-deleted row is restored
  /// and takes the new values, keeping its identity and creation time. A live
  /// row with the same key is a field error on the last key column.
  // --8<-- [start:create]
  Future<BeakRecord> create(
    BeakRecord input, {
    BeakFilter? scope,
    BeakValidationQuery? validationQuery,
  }) async {
    final prepared = prepareCreate(input);
    _requireWithinScope(prepared, scope);
    await validateCandidate(prepared, validationQuery: validationQuery);
    return await beakRestoreSoftDeleted(
          model,
          dataSource,
          prepared,
          now: _now,
        ) ??
        await dataSource.create(model.table, prepared);
  }
  // --8<-- [end:create]

  /// Validates the provided fields of [input] (partial semantics), stamps
  /// `updated_at` when the model declares it, and applies the update.
  ///
  /// The record must be inside [scope] before the update and must still be
  /// inside it after: a change that would move it out (to another owner, say)
  /// is refused with a [BeakAuthorizationException].
  Future<BeakRecord> update(
    Object id,
    BeakRecord input, {
    BeakFilter? scope,
    DateTime? expectedUpdatedAt,
    BeakValidationQuery? validationQuery,
  }) => _serialized(id, () async {
    // Read first when scoped or when checking the version: an update whose
    // WHERE the client controls is the same hole as a query whose filter it
    // controls.
    final stored = await _requireInScope(id, scope);
    final stampsRevision =
        model.columnByKey(model.updatedAtColumnKey) is BeakDateTimeColumn;
    final current = stampsRevision || expectedUpdatedAt != null
        ? await getOne(id)
        : null;
    if (expectedUpdatedAt != null) {
      _requireUnchangedSince(expectedUpdatedAt, current!, id);
    }
    final prepared = const BeakValidation().applyDefaults(
      model,
      input,
      includeMissing: false,
    );
    if (stored != null &&
        prepared.values.keys.any(beakScopeColumnKeys(scope, model).contains)) {
      _requireWithinScope(
        BeakRecord(values: {...stored.values, ...prepared.values}),
        scope,
      );
    }
    await validateCandidate(
      prepared,
      recordId: id,
      scope: scope,
      validationQuery: validationQuery,
    );
    var values = prepared.values;
    if (stampsRevision) {
      values = {
        ...values,
        model.updatedAtColumnKey: BeakDateTimeValue(
          beakRevisionTimestamp(
            _now(),
            previous: switch (current?[model.updatedAtColumnKey]) {
              BeakDateTimeValue(:final value) => value,
              _ => null,
            },
          ),
        ),
      };
    }
    return dataSource.update(model.table, id, BeakRecord(values: values));
  });

  /// Throws a [BeakConflictException] when the stored `updated_at` has moved
  /// past [expected].
  ///
  /// Two people editing the same record is normal in an admin panel, and the
  /// default — last write wins, silently — is how the first person's work
  /// disappears. A 409 lets the panel say so instead.
  void _requireUnchangedSince(
    DateTime expected,
    BeakRecord current,
    Object id,
  ) {
    final DateTime? stored = switch (current[model.updatedAtColumnKey]) {
      final BeakDateTimeValue value => value.value,
      _ => null,
    };
    if (stored == null) {
      throw BeakValidationException(
        'Model "${model.table}" does not stamp "${model.updatedAtColumnKey}", so a '
        'record cannot be updated conditionally.',
      );
    }
    if (!beakRevisionMatches(expected, stored)) {
      throw BeakConflictException(
        'Record "$id" of "${model.table}" changed since it was read '
        '(expected $expected, found $stored).',
      );
    }
  }

  /// Deletes the record with primary key [id] — softly for soft-deleting
  /// models unless [force], and only if [scope] admits it.
  Future<void> delete(Object id, {bool force = false, BeakFilter? scope}) =>
      _serialized(id, () async {
        // A force delete may target an already soft-deleted record — that is
        // the whole point of emptying a trash — so the scope check reads
        // through it.
        await _requireInScope(id, scope, withTrashed: force);
        return dataSource.delete(model.table, id, force: force);
      });

  /// Clears the soft-delete marker on the record with primary key [id],
  /// if [scope] admits it.
  ///
  /// The scope check reads through the trash, since a scoped principal must
  /// still be able to restore their own deleted rows.
  Future<BeakRecord> restore(Object id, {BeakFilter? scope}) =>
      _serialized(id, () async {
        await _requireInScope(id, scope, withTrashed: true);
        return dataSource.restore(model.table, id);
      });

  // The writers of each record of a data source, so the version check of an
  // update and the write that follows it are not interleaved with another
  // edit of the same record. Keyed by data source: a graph commit's
  // transaction has a source of its own and guards itself in SQL.
  static final Expando<Map<String, Completer<void>>> _writers =
      Expando<Map<String, Completer<void>>>();

  /// Runs [write] once every earlier write of record [id] has finished.
  ///
  /// Serializes edits within this process. Across processes the only atomic
  /// version check is a graph commit's `expectedUpdatedAt`, which is one SQL
  /// statement.
  Future<T> _serialized<T>(Object id, Future<T> Function() write) async {
    final writers = _writers[dataSource] ??= {};
    final String key = '${model.table}/$id';
    final Completer<void>? earlier = writers[key];
    final finished = Completer<void>();
    writers[key] = finished;
    try {
      await earlier?.future;
      return await write();
    } finally {
      finished.complete();
      if (identical(writers[key], finished)) writers.remove(key);
    }
  }

  /// Throws when [image], the record a write would leave behind, falls outside
  /// [scope].
  void _requireWithinScope(BeakRecord image, BeakFilter? scope) {
    if (!beakScopeAdmits(scope, image)) {
      throw BeakAuthorizationException(
        'The record would be outside your permitted scope of '
        '"${model.table}".',
      );
    }
  }

  /// The record with primary key [id] when [scope] admits it, and `null` when
  /// there is no scope to ask.
  ///
  /// Throws a [BeakNotFoundException] when [scope] excludes the record.
  ///
  /// Deliberately a no-op rather than a read when unscoped: an unscoped write
  /// must not pay for a lookup, and — the reason this exists at all — must
  /// not inherit the soft-delete visibility rules of one. Force-deleting an
  /// already-trashed record is legitimate, and a `getOne` in the way of it is
  /// a 404 for something that plainly exists.
  Future<BeakRecord?> _requireInScope(
    Object id,
    BeakFilter? scope, {
    bool withTrashed = false,
  }) async {
    if (scope == null) {
      return null;
    }
    return await _scopedLookup(id, scope, withTrashed: withTrashed) ??
        (throw BeakNotFoundException(
          'No record of "${model.table}" with id "$id".',
        ));
  }

  /// The records whose primary keys appear in [ids], in one query, narrowed
  /// by [scope].
  Future<List<BeakRecord>> batchGet(
    List<Object> ids, {
    BeakFilter? scope,
  }) async {
    if (scope == null) {
      return dataSource.batchGet(model.table, ids);
    }
    final page = await dataSource.query(
      BeakQuerySpec(
        table: model.table,
        filter: _intersect(
          BeakFieldFilter.forKey(
            model.primaryKey.key,
            BeakOperator.inList,
            BeakValue.of(ids),
          ),
          scope,
        ),
        pagination: BeakPagination(perPage: ids.length.clamp(1, 1000)),
      ),
    );
    return page.items;
  }

  /// Links [relatedIds] through the to-many relation [relationKey], if
  /// [scope] admits the owning record.
  Future<void> attach(
    Object id,
    String relationKey,
    List<Object> relatedIds, {
    BeakFilter? scope,
  }) async {
    toManyRelation(relationKey);
    await _requireInScope(id, scope);
    return dataSource.attach(model.table, id, relationKey, relatedIds);
  }

  /// Unlinks [relatedIds] from the to-many relation [relationKey], if [scope]
  /// admits the owning record.
  Future<void> detach(
    Object id,
    String relationKey,
    List<Object> relatedIds, {
    BeakFilter? scope,
  }) async {
    toManyRelation(relationKey);
    await _requireInScope(id, scope);
    return dataSource.detach(model.table, id, relationKey, relatedIds);
  }

  /// The to-many relationship [relationKey] of the model: the kind attach and
  /// detach work on.
  ///
  /// Throws a [BeakNotFoundException] for an unknown key and a
  /// [BeakValidationException] for a relationship that is not to-many.
  BeakRelationship toManyRelation(String relationKey) {
    final relationship = model.relationshipByKey(relationKey);
    if (relationship == null) {
      throw BeakNotFoundException(
        'Model "${model.table}" has no relation "$relationKey".',
      );
    }
    if (relationship is! BeakBelongsToMany && relationship is! BeakHasMany) {
      throw BeakValidationException(
        'Relation "$relationKey" of "${model.table}" is a '
        '${relationship.runtimeType}; attach/detach need a to-many relation.',
      );
    }
    return relationship;
  }

  /// Fails unless every id in [ids] names a record of [related] that [scope]
  /// admits, checking the whole selection in one query so a request naming
  /// many ids costs one read. Throws a [BeakNotFoundException] naming the
  /// first id that is missing or outside [scope].
  Future<void> requireReferences(
    BeakModel related,
    List<Object> ids, {
    BeakFilter? scope,
  }) async {
    if (ids.isEmpty) return;
    final found = await BeakResourceService(
      related,
      dataSource,
    ).batchGet(ids, scope: scope);
    final present = {
      for (final record in found)
        record[related.primaryKey.key]?.raw.toString(),
    };
    for (final id in ids) {
      if (!present.contains(id.toString())) {
        throw BeakNotFoundException(
          'No record of "${related.table}" with id "$id".',
        );
      }
    }
  }

  /// Applies declared enum defaults, generated identities and timestamps once.
  /// Graph writes use this before their authorization and validation checks.
  /// Explicit nulls remain null for enum validation; only omissions default.
  BeakRecord prepareCreate(BeakRecord input) {
    final values = {
      ...const BeakValidation().applyDefaults(model, input).values,
    };
    final primaryKey = model.primaryKey;
    if (primaryKey is BeakStringColumn && _isUnset(values[primaryKey.key])) {
      values[primaryKey.key] = BeakStringValue(_generateId());
    }
    final stamp = BeakDateTimeValue(beakRevisionTimestamp(_now()));
    for (final columnKey in [
      model.createdAtColumnKey,
      model.updatedAtColumnKey,
    ]) {
      if (model.columnByKey(columnKey) is BeakDateTimeColumn &&
          _isUnset(values[columnKey])) {
        values[columnKey] = stamp;
      }
    }
    return BeakRecord(values: values, relations: input.relations);
  }

  /// Whether the caller provided no usable value: absent entirely, or an
  /// explicit JSON `null` ([BeakNullValue]) — e.g. an empty create-form
  /// field — which must not defeat id minting or timestamp stamping.
  static bool _isUnset(BeakValue? value) =>
      value == null || value is BeakNullValue;
}
