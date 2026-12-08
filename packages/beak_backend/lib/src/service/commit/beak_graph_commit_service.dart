import 'dart:async';
import 'dart:convert';

import 'package:beak_core/beak_core.dart';
import 'package:crypto/crypto.dart';
import 'package:worm/worm.dart';

import '../../auth/beak_action_policy.dart';
import '../../auth/beak_capability_policy.dart';
import '../../auth/beak_policy.dart';
import '../../auth/beak_field_policy.dart';
import '../../auth/beak_query_authorizer.dart';
import '../../common/beak_canonical_json.dart';
import '../../common/beak_unexpected_error_listener.dart';
import '../../data/worm/worm_data_source.dart';
import '../../data/worm/beak_adapter_errors.dart';
import '../beak_commit_receipts_created_at_migration.dart';
import '../beak_commit_receipts_migration.dart';
import '../beak_framework_tables.dart';
import '../beak_resource_service.dart';
import '../../common/beak_revision_timestamp.dart';
import '../beak_scope_match.dart';
import '../beak_validation_query.dart';
import '../validation_service.dart';
import 'beak_tree_rule.dart';

part 'commit_authorization.dart';
part 'commit_receipts.dart';
part 'graph_validation.dart';
part 'operation_runner.dart';
part 'plan_preparation.dart';
part 'save_hooks.dart';

/// Authenticated graph persistence with transactional or explicit staged receipts.
///
/// Over a [WormDataSource] on a transactional adapter a graph is one atomic
/// transaction with a durable receipt. Apply [BeakCommitReceiptsMigration]
/// and [BeakCommitReceiptsCreatedAtMigration] before accepting commits (or
/// map [receipts] onto a table another migration system owns). Receipts have
/// no automatic expiry: an old idempotency key never becomes a new write
/// until [pruneReceipts] removes its receipt.
///
/// Over any other [BeakDataSource] (a custom source, `InMemoryBeakDataSource`)
/// the graph is staged: every operation is authorized up front, then written
/// through the source's ordinary CRUD calls in dependency order, stopping at
/// the first failed or uncertain write, with no rollback. Receipts live in
/// this service's memory, capped at [maxStagedReceipts], so a restart forgets
/// them and a replay after one is a new save. Behaviors, `preparePlan` and
/// `finalizePlan` need the atomic path.
final class BeakGraphCommitService {
  /// Binds persistence and authorization once per backend.
  ///
  /// [now] and [generateId] are the clock and the primary-key mint behind
  /// every write the graph performs (defaults: [DateTime.now] and a v4 uuid),
  /// the same seams the per-record routes take.
  BeakGraphCommitService({
    required this.registry,
    required this.source,
    BeakPolicy policy = const BeakAllowAllPolicy(),
    this.preparePlan,
    this.finalizePlan,
    this.executeOperation,
    this.trees = const [],
    this.mapException,
    this.onUnexpectedError,
    this.receipts = BeakCommitReceiptTable.beak,
    this.maxStagedReceipts = defaultMaxStagedReceipts,
    DateTime Function()? now,
    String Function()? generateId,
  }) : policy = BeakCapabilityPolicy.enforcing(policy),
       _now = now ?? DateTime.now,
       _generateId = generateId {
    if (maxStagedReceipts < 1) {
      throw BeakConfigurationException(
        'maxStagedReceipts must be at least 1, got $maxStagedReceipts.',
      );
    }
  }

  /// How many staged receipts a non-worm source keeps unless told otherwise.
  static const int defaultMaxStagedReceipts = 1024;

  final DateTime Function() _now;
  final String Function()? _generateId;

  /// Registered resource metadata.
  final BeakModelRegistry registry;

  /// The source the graph is written through: a [WormDataSource] whose
  /// adapter owns writes and receipts, or any other [BeakDataSource].
  final BeakDataSource source;

  /// Authoritative policy, checked for every graph node.
  ///
  /// The service asks it through a wrapper that refuses every operation the
  /// model's `capabilities` leave out first, so this is the policy given to
  /// the constructor with that check in front of it.
  final BeakPolicy policy;

  /// Optional authoritative aggregate validation and derived-value calculation.
  /// Requires a transactional adapter; no partially prepared graph is accepted.
  final BeakSavePlanPreparer? preparePlan;

  /// Transactional post-validation writes, with resulting record identities.
  final BeakSavePlanFinalizer? finalizePlan;

  /// Optional transactional persistence override for existing domain use cases.
  final BeakSaveOperationExecutor? executeOperation;

  /// Trees every save has to keep shapely, validated in this transaction.
  final List<BeakTreeRule> trees;

  /// Maps a host exception thrown by [preparePlan], [executeOperation] or
  /// [finalizePlan] to a [BeakException], so the caller gets a typed status and
  /// message instead of an internal error. Return `null` to leave the failure
  /// as it is.
  final BeakException? Function(Object error, StackTrace stackTrace)?
  mapException;

  /// Receives the failures a save answers with a receipt but an operator must
  /// hear about (see [beakIsUnexpectedError]): an untyped error of a write or
  /// a hook, or a configuration, storage or internal failure.
  ///
  /// A failed save is still a `200` whose receipt says what happened, so the
  /// error-mapping middleware never sees these. Refusals (validation,
  /// authorization, a conflict) are the caller's answer and are not reported.
  final BeakUnexpectedErrorListener? onUnexpectedError;

  /// The durable receipt store (worm sources only).
  final BeakCommitReceiptTable receipts;

  /// The most receipts kept in memory for a source that is not a
  /// [WormDataSource]; the oldest are forgotten first.
  final int maxStagedReceipts;

  // Receipts of a source that has no table to keep them in, oldest first.
  final Map<String, _StagedReceipt> _stagedReceipts = {};

  // Serializes in-process saves on an adapter whose transactions cannot run
  // side by side (one connection, or a store in process memory), and on a
  // source without an adapter, whose receipts live in this process. A pooled
  // adapter isolates concurrent transactions itself; there, as between server
  // processes, the receipt primary key settles two saves of one request.
  static final Expando<Future<void>> _tails = Expando<Future<void>>();

  /// Guarantees of this source, without assuming every adapter can transact.
  ///
  /// A source that is not a [WormDataSource] promises only conditional
  /// writes, and only when it is a [BeakConditionalWriteDataSource].
  BeakCommitCapabilities get commitCapabilities => switch (source) {
    final WormDataSource worm => BeakCommitCapabilities(
      atomicGraph: worm.adapter.capabilities.supportsTransactions,
      durableReceipts: true,
      idempotentReplay: worm.adapter.capabilities.supportsTransactions,
      conditionalWrites: true,
    ),
    BeakConditionalWriteDataSource() => const BeakCommitCapabilities(
      conditionalWrites: true,
    ),
    _ => const BeakCommitCapabilities(),
  };

  /// Saves or resumes a graph under the requesting principal's receipt namespace.
  Future<BeakSaveResult> commit(
    BeakSavePlan plan, {
    BeakPrincipal? principal,
  }) async {
    _requireExecutablePlan(plan);
    final BeakDataSource data = source;
    return _inTurn(
      switch (data) {
        WormDataSource(:final adapter)
            when adapter.capabilities.supportsTransactions &&
                adapter.capabilities.supportsConcurrentTransactions =>
          null,
        WormDataSource(:final adapter) => adapter,
        _ => data,
      },
      () async {
        if (data is! WormDataSource) return _commitStaged(plan, principal);
        final result = await _commit(data, plan, principal);
        final receipt = await _receipt(
          data.adapter,
          _key(plan.saveId, principal),
        );
        final prepared = receipt == null
            ? plan
            : BeakSavePlan.fromJson(
                _decodeMap(receipt[receipts.requestJsonColumn]),
              );
        return _redact(result, prepared, principal);
      },
    );
  }

  // Runs [save] once every earlier save queued on [lock] has finished, or at
  // once when there is no [lock] to wait on.
  static Future<T> _inTurn<T>(Object? lock, Future<T> Function() save) async {
    if (lock == null) return save();
    final preceding = _tails[lock] ?? Future<void>.value();
    final released = Completer<void>();
    _tails[lock] = released.future;
    await preceding;
    try {
      return await save();
    } finally {
      released.complete();
    }
  }

  Future<BeakSaveResult> _commit(
    WormDataSource worm,
    BeakSavePlan plan,
    BeakPrincipal? principal,
  ) async {
    // --8<-- [start:commitReplay]
    final (:key, :hash) = _identify(plan, principal);
    final request = _encodeRequest(plan);
    final existing = await _receipt(worm.adapter, key);
    if (existing != null && existing[receipts.requestHashColumn] != hash) {
      throw const BeakConflictException(
        'Save identity was reused with different content.',
      );
    }
    plan.orderedOperations(registry);
    if (existing != null) {
      final prior = _decodeReceipt(existing);
      if (prior.complete ||
          prior.hasUnknown ||
          prior.mode == BeakSaveMode.atomic) {
        await _authorizeReceipt(
          BeakSavePlan.fromJson(
            _decodeMap(existing[receipts.requestJsonColumn]),
          ),
          principal,
          prior,
        );
        return prior;
      }
    }
    // --8<-- [end:commitReplay]
    if (!worm.adapter.capabilities.supportsTransactions) {
      _requireNoGraphPreparation(plan);
      if (existing == null) {
        final refused = await _refusalBeforeWrite(plan, principal);
        if (refused != null) {
          if (!_refusedByPolicy(refused)) {
            await _insertReceipt(worm.adapter, key, request, hash, refused);
          }
          return refused;
        }
      }
      final previous = existing == null ? null : _decodeReceipt(existing);
      if (existing == null) {
        await _insertReceipt(worm.adapter, key, request, hash, _pending(plan));
      }
      var expectedReceipt = existing == null
          ? _encodeResult(_pending(plan))
          : switch (existing[receipts.resultJsonColumn]) {
              final String value => value,
              _ => throw const BeakConfigurationException(
                'Malformed durable save receipt.',
              ),
            };
      return executeBeakSavePlan(
        plan: plan,
        registry: registry,
        previous: previous,
        run: (op, ids) => _run(op, ids, worm, principal, input: op),
        checkpoint: (result) async {
          await _writeReceipt(
            worm.adapter,
            key,
            result,
            expectedJson: expectedReceipt,
          );
          expectedReceipt = _encodeResult(result);
        },
      );
    }
    try {
      // --8<-- [start:commitTransaction]
      return await worm.adapter.transaction((adapter) async {
        await _insertReceipt(adapter, key, request, hash, _pending(plan));
        late final WormDataSource transactional;
        transactional = WormDataSource(
          registry,
          adapter: adapter,
          now: _now,
          authorizeRead: (ref) async {
            await _read(ref, const {}, transactional, principal);
          },
        );
        final prepared = await _prepare(plan, transactional, principal);
        final previousParents = await _validationParents(
          prepared.operations
              .map((operation) => operation.target)
              .where((ref) => ref.id != null),
          transactional,
        );
        _validatePreparedPlan(plan, prepared);
        if (preparePlan != null ||
            plan.action != null ||
            registry.all.any((model) => !model.behavior.isEmpty)) {
          await adapter.update(
            UpdateDescriptor(
              table: receipts.table,
              values: {receipts.requestJsonColumn: _encodeRequest(prepared)},
              where: StringField(receipts.keyColumn).eq(key),
            ),
          );
        }
        final result = await executeBeakSavePlan(
          plan: prepared,
          registry: registry,
          mode: BeakSaveMode.atomic,
          run: (op, ids) => _run(
            op,
            ids,
            transactional,
            principal,
            plan: prepared,
            input: plan.operations
                .where((input) => input.id == op.id)
                .firstOrNull,
          ),
        );
        if (!result.complete) throw _Rollback(result);
        await _validateFinalGraph(
          prepared,
          result,
          transactional,
          principal,
          previousParents,
        );
        try {
          await finalizePlan?.call(prepared, result, transactional, principal);
        } on BeakException catch (error, stackTrace) {
          _report(error, stackTrace);
          throw _Rollback(_rejected(prepared, error, BeakSaveMode.atomic));
        }
        await _writeReceipt(adapter, key, result);
        return result;
      });
      // --8<-- [end:commitTransaction]
    } on _Rollback catch (abort) {
      // --8<-- [start:commitRollback]
      final rolledBack = BeakSaveResult(
        saveId: plan.saveId,
        mode: BeakSaveMode.atomic,
        rootOperationId: abort.result.rootOperationId,
        outcomes: [
          for (final result in abort.result.outcomes)
            BeakOperationResult(
              id: result.id,
              status: BeakWriteOutcome.unapplied,
              error: result.error,
              reason: result.error == null
                  ? BeakOperationReason.rolledBack
                  : BeakOperationReason.rejected,
            ),
        ],
      );
      if (!_refusedByPolicy(rolledBack)) {
        try {
          await _insertReceipt(worm.adapter, key, request, hash, rolledBack);
        } on UniqueConstraintException {
          // A competing process rejected, or saved, this same request while
          // ours ran: its verdict is the one on record.
          final winner = await _winnerOf(worm, key, hash, principal);
          if (winner == null) rethrow;
          return winner;
        }
      }
      return rolledBack;
      // --8<-- [end:commitRollback]
    } on UniqueConstraintException {
      // A competing process committed this save while our insert waited.
      final winner = await _winnerOf(worm, key, hash, principal);
      if (winner == null) rethrow;
      return winner;
    }
  }

  /// Saves [plan] through a source that is not a [WormDataSource]: every
  /// operation is authorized before the first write, then the writes run in
  /// dependency order and stop at the first one that does not apply.
  Future<BeakSaveResult> _commitStaged(
    BeakSavePlan plan,
    BeakPrincipal? principal,
  ) async {
    final (:key, :hash) = _identify(plan, principal);
    final _StagedReceipt? existing = _stagedReceipts[key];
    if (existing != null && existing.hash != hash) {
      throw const BeakConflictException(
        'Save identity was reused with different content.',
      );
    }
    plan.orderedOperations(registry);
    if (existing != null &&
        (existing.result.complete || existing.result.hasUnknown)) {
      await _authorizeReceipt(existing.plan, principal, existing.result);
      return _redact(existing.result, existing.plan, principal);
    }
    _requireNoGraphPreparation(plan);
    final BeakSavePlan stored = _withoutSecrets(plan);
    void keep(BeakSaveResult result) => _keepStaged(key, (
      hash: hash,
      plan: stored,
      result: _resultWithoutSecrets(result),
    ));
    if (existing == null) {
      final BeakSaveResult? refused = await _refusalBeforeWrite(
        plan,
        principal,
      );
      if (refused != null) {
        if (!_refusedByPolicy(refused)) keep(refused);
        return _redact(refused, plan, principal);
      }
    }
    final BeakSaveResult result = await executeBeakSavePlan(
      plan: plan,
      registry: registry,
      previous: existing?.result,
      run: (op, ids) => _run(op, ids, source, principal, input: op),
      checkpoint: (result) async => keep(result),
    );
    return _redact(result, plan, principal);
  }

  /// Deletes receipts saved at least [olderThan] ago, and returns how many
  /// went. Nothing calls this for you.
  ///
  /// The same as [BeakCommitReceiptTable.prune] on [receipts] over this
  /// service's adapter, with this service's clock unless [now] is given. A
  /// host that has no service instance (a generated one) calls that directly.
  ///
  /// Only a [WormDataSource] keeps durable receipts. Over any other source the
  /// receipts live in memory, capped at [maxStagedReceipts], and there is
  /// nothing to prune: this throws a [BeakConfigurationException].
  Future<int> pruneReceipts({
    required Duration olderThan,
    DateTime Function()? now,
  }) async {
    final BeakDataSource data = source;
    if (data is! WormDataSource) {
      throw const BeakConfigurationException(
        'Only a worm data source keeps durable receipts to prune.',
      );
    }
    return receipts.prune(data.adapter, olderThan: olderThan, now: now ?? _now);
  }

  /// Returns durable outcomes without executing business mutations.
  Future<BeakSaveResult> recover(
    String saveId, {
    BeakPrincipal? principal,
  }) async {
    final String key = _key(saveId, principal);
    final BeakDataSource data = source;
    final (BeakSavePlan plan, BeakSaveResult result) = switch (data) {
      final WormDataSource worm => await _durableReceiptOf(worm, key, saveId),
      _ => _stagedReceiptOf(key, saveId),
    };
    await _authorizeReceipt(plan, principal, result);
    return _redact(result, plan, principal);
  }

  // Hands [error] to [onUnexpectedError] when an operator must hear of it.
  void _report(Object error, StackTrace stackTrace) {
    if (beakIsUnexpectedError(error)) {
      onUnexpectedError?.call(error, stackTrace);
    }
  }
}

const ValidationService _validation = ValidationService();

final class _Rollback implements Exception {
  const _Rollback(this.result);
  final BeakSaveResult result;
}
