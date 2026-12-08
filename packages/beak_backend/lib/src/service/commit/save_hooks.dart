part of 'beak_graph_commit_service.dart';

// --8<-- [start:BeakSavePlanHooks]
/// Validates and enriches a graph within its database transaction.
///
/// The callback may add derived writes, but must retain the request identity and
/// original operation identities. All resulting operations still pass normal
/// authorization and model validation. Successful replay never runs it again.
typedef BeakSavePlanPreparer =
    Future<BeakSavePlan> Function(
      BeakSavePlan plan,
      WormDataSource transaction,
      BeakPrincipal? principal,
    );

/// Enqueues durable effects or reserves shared capacity in the save transaction.
///
/// Runs once for a successful save, after graph validation and before its receipt.
/// Throwing a [BeakException] rolls back both the graph and finalizer writes.
/// Network effects belong in an outbox worker, never in this callback.
typedef BeakSavePlanFinalizer =
    Future<void> Function(
      BeakSavePlan plan,
      BeakSaveResult result,
      WormDataSource transaction,
      BeakPrincipal? principal,
    );

/// Delegates an authorized operation to an existing domain use case.
///
/// Runs only in the graph transaction, after policy, scope, field validation and
/// revision checks. Return null to use ordinary persistence. A handled write
/// skips ordinary SQL and remains subject to final graph validation and receipts.
/// Network effects must be queued for after commit rather than performed here.
typedef BeakSaveOperationExecutor =
    Future<BeakSaveOperationWrite?> Function(BeakSaveOperationContext context);

/// Context for one authorized, resolved operation inside its save transaction.
final class BeakSaveOperationContext {
  /// Supplies the operation and its resolved transaction-local data.
  const BeakSaveOperationContext({
    required this.plan,
    required this.operation,
    required this.model,
    required this.values,
    required this.existing,
    required this.id,
    required this.transaction,
    required this.principal,
  });

  /// Prepared plan, including its named action when present.
  final BeakSavePlan plan;

  /// Operation being executed; use [values] for resolved foreign keys.
  final BeakSaveOperation operation;

  /// Authoritative metadata for the target model.
  final BeakModel model;

  /// Validated input with defaults, identities and references resolved.
  final BeakRecord values;

  /// Stored record before this operation, or null for a create.
  final BeakRecord? existing;

  /// Resolved target identity, or null for a create.
  final Object? id;

  /// Source bound to the same transaction as the graph and receipt.
  final WormDataSource transaction;

  /// Authenticated caller accepted by the server policy.
  final BeakPrincipal? principal;

  /// The record as this operation leaves it: the stored [existing] values with
  /// the validated input [values] laid over them.
  ///
  /// What a domain write usually wants to read, so it sees the fields the
  /// client did not send as well as the ones it did.
  BeakRecord get merged => BeakRecord(
    values: {...?existing?.values, ...values.values},
    relations: existing?.relations ?? const {},
  );

  /// Refuses the operation unless it is a bare command: the only operation of
  /// its plan, an update, and carrying no values and no references.
  ///
  /// A command such as "cancel the order" has one effect, the one its domain
  /// write performs. Call this first so a client cannot attach changes to
  /// other fields to it. Throws a [BeakValidationException].
  void requireCommandOnly() {
    if (plan.operations.length != 1 ||
        operation.kind != BeakSaveOperationKind.update ||
        operation.values.values.isNotEmpty ||
        operation.references.isNotEmpty) {
      throw const BeakValidationException(
        'This command cannot change other values.',
      );
    }
  }
}

/// A completed domain write, or trusted scalar derivations for stock persistence.
final class BeakSaveOperationWrite {
  /// [record] is required for create/update and carries the persisted identity.
  /// Deletes and link writes need no record.
  const BeakSaveOperationWrite({this.record})
    : values = null,
      persistedId = null;

  /// Merges trusted, registered scalar values into the authorized input before
  /// ordinary persistence. Values are validated and cannot replace identity.
  /// Use this for server-owned bookkeeping without duplicating stock writes.
  const BeakSaveOperationWrite.withValues(this.values)
    : record = null,
      persistedId = null;

  /// A domain write that persisted the record with primary key [id].
  ///
  /// The service reads the stored row in the same transaction and returns it,
  /// so the use case needs no record to hand back, only the identity it
  /// created or changed (a `UuidValue` is read as its text). An update must
  /// name the operation's own target.
  const BeakSaveOperationWrite.persisted(Object id)
    : persistedId = id,
      record = null,
      values = null;

  /// Persisted record; the service rereads it before accepting the write.
  final BeakRecord? record;

  /// Primary key of the record a domain write persisted, or `null`.
  final Object? persistedId;

  /// Server-derived fields, or null when the domain write already persisted.
  final BeakRecord? values;
}
// --8<-- [end:BeakSavePlanHooks]
