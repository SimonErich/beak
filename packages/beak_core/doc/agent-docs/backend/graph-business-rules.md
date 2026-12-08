# Transactional business rules

> Write a preparePlan that validates and completes a whole record graph inside its transaction, and close the routes that could write around it.

An invoice total needs its lines. A variant is unique within its product, and a delivery slot can only be booked while it has room. None of that fits on one field, and none of it can be trusted to a form. After this page you can write a server-side preparer that sees the whole proposed graph, rejects it or completes it, and know which routes to close so nothing writes around it.

Form saves are graph commits: one `POST /api/commits` carries every record of the form, the server runs the rules, and the answer is a receipt. The rules run in the same database transaction as the writes, so a rejected graph leaves nothing behind. [Graph commits](../architecture/graph-commits.md) explains the machinery. This page is the author's side of it.

## At a glance

| Tool | Where it lives | Use it for |
| --- | --- | --- |
| Model `behavior` and `validationRules` | On the model, shared with the panel | Derived values, `editableWhen`, named actions, uniqueness. Runs on both sides automatically, see [Model behavior](../models/behavior.md) |
| `preparePlan` | Your class, wired in `lib/server.dart` | Rules across records: totals, snapshots, reconciliation, guarded counters. Server only |
| `executeOperation` | The same place | Existing domain use cases replace ordinary writes inside the save transaction |
| `finalizePlan` | The same place | Queueing effects after validation, see [Durable effects](durable-effects.md) |
| `graphOnly` | The same place | Closing the per-record routes so nothing writes around the rules |

Reach for shared behavior first, because the panel previews it. Reach for a preparer when the rule needs records the form does not hold, or must not be overridable by a client that skips the form. The shop wires exactly one preparer and one list of tables:

```dart title="examples/clean_beak_config/lib/server.dart"
/// Adds the example's transactional shop invariants to the generated host.
BeakServer beakServer(BeakServerDefaults defaults) => defaults.build(
  preparePlan: ShopGraphPreparer(defaults.registry).prepare,
  graphOnly: const [
    OrderModel(),
    OrderItemModel(),
    InvoiceModel(),
    InvoiceItemModel(),
    InvoiceVoucherModel(),
    ProductModel(),
    ProductVariantModel(),
    VariantAttributeModel(),
    ProductAttributeModel(),
    CategoryAttributeModel(),
    VoucherModel(),
    TaxRateModel(),
  ],
);
```

## The contract

Both hooks are plain function types. A preparer returns the plan to execute, and a finalizer returns nothing:

```dart title="packages/beak_backend/lib/src/service/commit/save_hooks.dart"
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
```

What the framework promises a preparer, and what it demands back:

- It runs after the client's operations passed the table-level policy check and field-write check, and after the built-in behavior pass. Application code never runs for a write the caller may not make.
- It receives a transaction-bound `WormDataSource`. Read through it, so calculation and persistence see the same snapshot.
- It must keep the save identity and root, and every original operation with its id, kind and target. It may add operations. Anything it adds still passes ownership, table policy and validation.
- It runs once per save. A replay of a completed save returns the stored receipt, and the preparer is not called again.

What it demands: break the identity rule and the request is a `500` with code `configuration` and the message `Graph preparation must retain each original operation identity and kind.` That is a programming error, and it is reported as one.

## Read the graph, not the database

`BeakCandidateGraph.open` loads the operations of the plan and overlays them on the stored records. Reads walk the graph as it will be after the save: drafts exist, removed rows are gone, changed values are the proposed ones. The shop's preparer, trimmed to its skeleton:

```dart title="examples/clean_beak_config/lib/domain/shop_graph_preparer.dart"
final class ShopGraphPreparer {
  /// Uses the same model registry as the generated server.
  const ShopGraphPreparer(this.registry);

  /// Metadata used to follow the submitted graph's owned relationships.
  final BeakModelRegistry registry;

  /// Validates the final graph and appends server-calculated invoice snapshots.
  Future<BeakSavePlan> prepare(
    BeakSavePlan plan,
    WormDataSource source,
    BeakPrincipal? principal,
  ) async {
    try {
      final graph = await BeakCandidateGraph.open(
        plan: plan,
        source: source,
        registry: registry,
        authorizeRead: source.authorizeRead,
      );
      _validateOwnership(plan, graph);
      for (final node in graph.nodes.toList()) {
        if (node.deleted || !node.changed) continue;
        switch (node.model) {
          case OrderModel():
            final profile = await graph.linked(node, OrderModel.profile);
            // ...
      for (final ref in invoiceRefs) {
        await _invoice(graph, await graph.load(ref));
      }
      return graph.build();
    } on FormatException catch (error) {
      throw BeakValidationException(error.message);
    }
  }
```

The vocabulary, all typed, none of it takes a column name:

| On | Method | Answers |
| --- | --- | --- |
| Graph | `nodes` | Every loaded record, deletions included. It is a snapshot, so loading more records while you iterate is safe |
| Graph | `load(ref)` | One record by stored or draft identity, loaded once |
| Graph | `linked(node, field)` | The record a to-one field points at, drafts included |
| Graph | `children(node, field, includeDeleted:)` | The final collection: additions in, removals out |
| Graph | `owners(node)`, `parents(node)` | The owning record of an owned child, or every inverse parent |
| Graph | `materialize(node, fields:)` | A record with the relations named by the fields loaded and overlaid |
| Node | `read(field)`, `original(field)` | The proposed value, and the value before this transaction |
| Node | `reference(field)`, `originalReference(field)` | A belongs-to identity, proposed and stored |
| Node | `changed`, `deleted`, `hasChanged(field)` | What this save does to the record |
| Node | `materiallyChanged(except:)` | Whether anything but the listed derived fields changed |
| Graph | `write`, `writeAll`, `link`, `restore`, `patch` | Changes to the plan, see below |
| Graph | `build()` | The enriched plan to return |

`BeakCandidateGraph.open` refuses a graph over `maxNodes` (default 10,000) with `The proposed graph is too large.`, so a rule that walks a whole table fails loudly and not slowly.

## Write what only the server may decide

A write on the graph does not touch the database. It replaces an operation of the plan, or adds one named `beak-derived-<n>`, and the executor persists the result. The shop derives every amount of an invoice from its lines and vouchers, and the client cannot author those:

```dart title="examples/clean_beak_config/lib/domain/shop_graph_preparer.dart"
final totals = ShopTotals.calculate(lines: lineInputs, vouchers: vouchers);
for (var index = 0; index < retainedItems.length; index++) {
  final total = totals.lines[index];
  graph.writeAll(retainedItems[index], [
    InvoiceItemModel.net.to(total.net),
    InvoiceItemModel.tax.to(total.tax),
    InvoiceItemModel.total.to(total.total),
  ]);
}
```

`ShopTotals.calculate` is the same pure function the form uses for its live preview, so the number the user saw and the number the server stores cannot disagree. `field.to(value)` encodes the value the way the column stores it (exact money as a scaled integer), and `graph.restore(node, fields)` returns server-derived columns to their stored values, which is how the shop keeps a client from editing an issued invoice's totals.

`graph.link(node, OrderModel.budgetAccount, ledger.ref)` sets a belongs-to field to a record that may be a draft of the same plan. The link keeps the draft's request-local identity, so a calculation can create a ledger and point an order at it in one atomic plan without inventing an id. Pass `null` to unlink. The node must be live, the field must belong to its model, and a draft target must have a create operation in the plan.

## Reject with a field

Throw a `BeakValidationException` and the whole graph is rolled back. The client gets a `200` receipt whose root operation is `unapplied`, with the message and `fieldErrors` it needs to mark the input. `field.invalid(message)` builds the exception from a typed field, so no rule spells a column key:

```dart title="examples/clean_beak_config/lib/domain/shop_graph_preparer.dart"
Never _invalid(BeakFieldRef<Object> field, String message) =>
    throw field.invalid(message);
```

A run against a scratch server whose preparer rejects a negative price shows what arrives:

```console
$ curl -s -X POST localhost:8392/api/commits -H 'content-type: application/json' -d "$PLAN"
{"saveId":"neg","mode":"atomic","outcomes":[{"id":"p","status":"unapplied","error":{"code":"validation","message":"A price cannot be negative.","fieldErrors":{"price":["A price cannot be negative."]}},"reason":"rejected"}]}
```

| A preparer throws | The caller sees | Stored |
| --- | --- | --- |
| A `BeakException` (validation, conflict, authorization) | `200` receipt, `unapplied`, `reason: rejected`, the exception's code and message | A rejected receipt, replayed for the same `saveId` |
| Anything else | `500` `internal`, `Internal server error.` | Nothing. A retry runs the preparer again, and the error goes to `onUnexpectedError` |

Throw the typed exception for anything a user can fix, and let a bug be a bug. Field errors ride on the first operation of the plan, which is what the form maps back to inputs.

## Reserve shared capacity

Some rules are about a resource many saves compete for: seats in a delivery slot, a company's monthly budget. A read followed by a write races with another save between the two. Foodio's preparer moves a counter with a compare-and-set inside the transaction, and refuses when the result would pass the limit:

```dart title="examples/foodio-adminpanel/lib/domain/foodio_order_preparer.dart"
/// Moves a guarded [counter] of the [ref] account by [delta] when it stays
/// within [limit] (less [used] already committed elsewhere).
Future<void> _counter(
  WormDataSource source,
  BeakRecordRef ref,
  BeakScalarField<int> counter,
  int delta, {
  required BeakScalarField<int> limit,
  required BeakFieldRef<Object> errorField,
  BeakScalarField<int>? used,
}) async {
  final row = await source.find(counter.model, ref.id!);
  if (row == null) {
    throw errorField.invalid('The reservation account no longer exists.');
  }
  final before = counter.require(row);
  final after = before + delta;
  final committed = used == null ? 0 : used.require(row);
  if (after < 0 || after + committed > limit.require(row)) {
    throw errorField.invalid(
      counter == DeliverySlotModel.reservedOrders
          ? 'This delivery slot is full.'
          : 'Insufficient company budget. Choose an eligible private payment profile.',
    );
  }
  final changed = await _compareAndSet(
    source,
    ref.id!,
    counter,
    expected: before,
    next: after,
  );
  if (!changed) {
    throw const BeakConflictException(
      'The reservation changed. Reload before trying again.',
    );
  }
}
```

The write goes through the transaction-bound `source`, not through the graph, so it lands immediately. It is still safe, because the transaction and the receipt are one unit: if any later step rejects the save, the counter moves back with everything else. A concurrent save that got there first makes `_compareAndSet` fail, and the caller gets a rejected receipt with the `conflict` code, telling it to reload.

## Close the direct routes

A rule in a preparer is worthless if `PATCH /api/orders/<id>` writes around it. `graphOnly` names the models whose create, update, delete, restore, attach and detach routes answer `422` and point at the commit endpoint, once the policy has let the caller make that write: an anonymous request still gets its `401`. Reads, `validate`, `capabilities`, export and uploads stay open.

```console
$ curl -s -w ' [%{http_code}]\n' -X POST localhost:8392/api/products -H 'content-type: application/json' -d '{"name":"x","price":1}'
{"code":"validation","message":"This resource must be saved through a graph commit.","requestId":"19917d7ad55a473b"} [422]
```

The router also closes a table without being asked when its model declares `behavior`, when it is an owned child of a model with `editableWhen`, or when another model's shared rules load it. List every table your preparer reasons about, owned children included: the shop lists items, vouchers and attribute rows next to their parents, since a direct write to a child would bypass a rule on its parent.

`graphOnly` needs no `preparePlan`: list a table to close its direct routes and every save of it goes through `POST /api/commits`, where the usual authorization and validation still run. Two checks protect the rest of the wiring. `preparePlan`, `executeOperation`, `finalizePlan` and tables closed by behavior or shared rules need a `WormDataSource`, which the router checks at build time, and a transactional adapter, which a commit checks when it runs.

## Revision guards and replay

Graph updates and deletes carry `expectedUpdatedAt`, and the write is conditional on the exact stored timestamp, so two editors cannot overwrite each other. A conflict arrives as a receipt with `error.code == 'conflict'`. An unchanged update keeps its timestamp and still returns an applied receipt. [Graph commits](../architecture/graph-commits.md#conditional-writes) has the mechanics.

A confirmed replay returns the previous result without recalculating against a changed catalog, which is why an invoice that was priced last Tuesday is still that price today. Reusing a `saveId` with different content is a `409`:

```console
{"code":"conflict","message":"Save identity was reused with different content.","requestId":"0001ce89b7c98f82"} [409]
```

## Test the rules

Test a preparer without a server. `BeakGraphCommitService` takes the hook directly, so a test hands it a plan and reads the receipt. This one proves that a rejected preparation rolls back its own side effects:

```dart title="packages/beak_backend/test/src/service/beak_commit_preparer_test.dart"
test('a rejected preparation rolls back its writes as well', () async {
  final service = BeakGraphCommitService(
    registry: createApiRegistry(),
    source: source,
    preparePlan: (plan, transaction, principal) async {
      await transaction.create(
        'notes',
        BeakRecord.fromRow({'id': 'side-effect', 'title': 'Rollback'}),
      );
      throw const BeakValidationException('Invalid invoice');
    },
  );
  final result = await service.commit(_plan());
  expect(result.complete, isFalse);
  expect(result.hasUnknown, isFalse);
  expect(result.outcomes.single.error?.code, BeakErrorCode.validation);
  expect((await service.recover('prepared-note')).toJson(), result.toJson());
  expect((await source.query(const BeakQuerySpec(table: 'notes'))).total, 0);
});
```

For the whole path, the shop's `ShopTestApi` starts the real host on `sqlite::memory:` and posts through `BeakClient`, see [Running the server](running-the-server.md#test-the-same-host). Its tests save a valid order graph and replay it, then save one with an invalid child and check that nothing of the graph was written:

```dart title="examples/clean_beak_config/test/shop_api_test.dart"
test(
  'one final graph save creates owned lines and survives replay',
  () async {
    final plan = _orderPlan('valid-order', quantity: 2);
    final result = await client.commit(plan);
    expect(result.complete, isTrue, reason: '${result.toJson()}');
    expect(result.mode, BeakSaveMode.atomic);
    final replayed = await client.commit(plan);
    expect(replayed.identities, result.identities);
    final recovered = await client.recoverCommit(plan.saveId);
    expect(recovered.identities, result.identities);

    final orders = await client.query(
      const OrderModel().query(
        filter: OrderModel.reference.eq('SHOP-001'),
        relationLoads: const [BeakRelationLoad('items')],
      ),
    );
    expect(orders.total, 1);
    expect(orders.items.single.asOrder.items.single.quantity, 2);
    expect(orders.items.single.asOrder.customerId, ShopSeedIds.ada);
  },
);

test(
  'invalid child validation leaves the whole order graph unapplied',
  () async {
    final result = await client.commit(
      _orderPlan('invalid-order', quantity: 0),
    );
    expect(result.complete, isFalse);
    expect(
      result.outcomes.every(
        (outcome) => outcome.status == BeakWriteOutcome.unapplied,
      ),
      isTrue,
    );
    final orders = await client.query(const OrderModel().query());
    expect(orders.total, 1);
    expect(orders.items.single.asOrder.id, ShopSeedIds.order);
  },
);
```

Assert three things per rule: the accepted graph gets the derived values, the rejected one leaves no rows, and a direct `POST` to a `graphOnly` table is a `422`.

## Rules and limits

| Rule | Consequence |
| --- | --- |
| Preparers, finalizers and tables closed by behavior or shared rules need a `WormDataSource` on a transactional adapter | A data source that is not worm makes the router refuse to build. An adapter without transactions makes every commit refuse with `Graph preparation requires a transactional data source.` A plain `graphOnly` list has no such need |
| A preparer must keep the save identity, the root and each original operation | Otherwise `500` `configuration`. It may add operations freely |
| A preparer's reads apply no row scope | The transaction-bound source is unscoped, so a rule can count rows the caller cannot see. Pass `authorizeRead: transaction.authorizeRead` to `BeakCandidateGraph.open` and the records the plan names are checked against the caller's `canView` and row scope |
| Field-write checks cover client-sent operations only | Operations a preparer adds skip that check, and keep every other one |
| An untyped exception is a `500` and stores no receipt | Throw `BeakValidationException` for user errors. Retries run the preparer again |
| A plan that decodes but is invalid (unknown field, cycle, duplicate id) is a `422` | `Invalid save plan: ...` names the problem, before any hook runs. The panel always sends valid plans |
| Plan size is bounded | `saveId` up to 200 characters, 1000 operations, 10,000 graph nodes |
| A graph commit needs `BeakCommitReceiptsMigration` and `BeakCommitReceiptsCreatedAtMigration` applied | Every generated host lists them. Run `beak migrate` before the first save |
| Receipt retention is explicit | `BeakCommitReceiptTable.prune` (or the service's `pruneReceipts`) removes receipts whose `created_at` is strictly older than the cutoff. A host may schedule it; no pruning runs automatically. Replaying an expired identity can perform a new write |

## Reuse an existing domain write

`executeOperation` on `beakApiRouter` or `BeakGraphCommitService` runs after each operation's authorization, field and scalar validation, scope and revision checks. Its `BeakSaveOperationContext` holds the prepared plan, resolved values, existing record, identity, principal and transaction source. Return null to keep ordinary persistence, or `BeakSaveOperationWrite` to replace it. Creates and updates return their persisted record; delete and link operations need no record. Final graph validation and durable receipts still apply. A replay never calls the executor again.

For trusted bookkeeping that belongs in ordinary persistence, return `BeakSaveOperationWrite.withValues(BeakRecord(...))`. The service merges these scalar values into the prepared create or update. Columns must be registered, scalar rules and row scope still apply, and the primary key cannot change. Relations require ordinary graph operations. Client-supplied read-only values are rejected before this hook runs, so an import lock or version field can be derived on the server without making it writable in the panel.

Handled updates preserve the locked identity and re-read the persisted row. When a legacy use case leaves its timestamp unchanged, Beak advances only the configured update timestamp to protect the next editor's revision guard. Implicit foreign-key existence checks run for new or changed links; unchanged stored links do not require read access to their targets. Explicit record rules keep their declared query requirements.

To hand over every commit setting in one value, pass `options:` to `defaults.build`, `BeakServer` or `beakApiRouter`. A `BeakCommitOptions` carries `preparePlan`, `finalizePlan`, `executeOperation`, `trees`, `mapException`, `graphOnly`, `tables` (where receipts and the outbox live) and `maxStagedReceipts`, plus `writes`: a `BeakWriteBindings` that is validated against the registry at startup and runs every operation through the handler its model's write binding names, so you never write the executor yourself. `writes` and `executeOperation` exclude each other. The individual parameters stay, and one you pass wins over the same field of `options`:

```dart
BeakServer beakServer(BeakServerDefaults defaults) => defaults.build(
  options: BeakCommitOptions(
    writes: shopWrites,
    trees: [categoryTree],
    graphOnly: const [OrderModel()],
  ),
);
```

Put models controlled by the executor in `graphOnly`; direct CRUD routes do not invoke this transaction hook. The [Serverpod integration](../serverpod/admin-app/write-bindings.md#implementing-it) explains handing the same transaction into typed ORM use cases.

## Verify it

Three requests prove a rule is really enforced, and none of them uses the panel:

```console
$ curl -s -w ' [%{http_code}]\n' -X POST localhost:8392/api/products ...        # direct write
$ curl -s -X POST localhost:8392/api/commits ... -d "$BAD_PLAN"                 # rejected graph
$ curl -s -X POST localhost:8392/api/products/query ... -d '{"table":"products"}'  # no partial rows
```

The first must answer `422`, the second a `200` receipt with `unapplied` and your field error, the third must not contain the rejected record. Replay the accepted plan with the same `saveId` and expect the same receipt, then change one value and expect `409`.

## Reference

- `packages/beak_backend/lib/src/service/commit/beak_graph_commit_service.dart`: `BeakGraphCommitService`.
- `packages/beak_backend/lib/src/service/commit/save_hooks.dart`: `BeakSavePlanPreparer`, `BeakSavePlanFinalizer`.
- `packages/beak_core/lib/src/data/beak_candidate_graph.dart`: `BeakCandidateGraph`, `BeakCandidateNode`.
- `packages/beak_backend/lib/src/endpoints/beak_resource_router.dart`: which tables `beakApiRouter` closes.
- `examples/clean_beak_config/lib/domain/shop_graph_preparer.dart` and `examples/foodio-adminpanel/lib/domain/foodio_order_preparer.dart`: two preparers in full.

## Continue reading

- [Durable effects](durable-effects.md) what happens after the rules pass and the mail has to go out.
- [Auth and policies](auth-and-policies.md) the checks that run before your preparer does.
- [Model behavior](../models/behavior.md) the shared half of the rules, previewed in the form.
- [Graph commits](../architecture/graph-commits.md) receipts, staged mode and conditional writes in depth.
