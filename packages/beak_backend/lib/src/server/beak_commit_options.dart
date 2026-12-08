import 'package:beak_core/beak_core.dart';

import '../service/beak_framework_tables.dart';
import '../service/commit/beak_graph_commit_service.dart';
import '../service/commit/beak_tree_rule.dart';
import '../writes/beak_write_bindings.dart';

/// Everything that shapes how graph commits run, in one value.
///
/// The generated host, `BeakServerDefaults.build`, `BeakServer` and
/// `beakApiRouter` all take one as `options`, so a setting reaches the commit
/// service by the same name on every layer:
///
/// ```dart
/// defaults.build(
///   options: BeakCommitOptions(
///     writes: shopWrites,
///     trees: [categoryTree],
///     graphOnly: const [OrderModel()],
///   ),
/// );
/// ```
///
/// The individual `preparePlan`, `finalizePlan`, `executeOperation`, `trees`,
/// `mapException`, `graphOnly`, `commitReceipts` and `maxStagedReceipts`
/// parameters those layers still accept are shorthands for the same fields:
/// when both are given, the individual parameter wins.
final class BeakCommitOptions {
  /// Creates options; every field is optional.
  const BeakCommitOptions({
    this.preparePlan,
    this.finalizePlan,
    this.executeOperation,
    this.writes,
    this.trees = const [],
    this.mapException,
    this.graphOnly = const [],
    this.tables = BeakFrameworkTables.beak,
    this.maxStagedReceipts,
  });

  /// Normalizes and validates a complete graph inside its transaction.
  final BeakSavePlanPreparer? preparePlan;

  /// Runs after a graph is written, inside the same transaction.
  final BeakSavePlanFinalizer? finalizePlan;

  /// Persists each operation itself, in place of the generated write.
  ///
  /// Mutually exclusive with [writes], which builds one from its bindings.
  final BeakSaveOperationExecutor? executeOperation;

  /// The write handler of every model, by the binding the model names.
  ///
  /// The router validates them against the registry at startup and persists
  /// each operation through the handler of its model. Mutually exclusive with
  /// [executeOperation].
  final BeakWriteBindings<Enum>? writes;

  /// Tree invariants enforced on every commit.
  final List<BeakTreeRule> trees;

  /// Turns a failure of the data source into a typed exception, or `null` to
  /// leave it unmapped.
  final BeakException? Function(Object error, StackTrace stackTrace)?
  mapException;

  /// Models whose per-record write routes are closed, leaving commits as the
  /// only way to write them.
  final List<BeakModel> graphOnly;

  /// Where the receipts and the outbox live (default: Beak's own tables).
  final BeakFrameworkTables tables;

  /// How many receipts a source without a database transaction keeps in
  /// memory (default: `BeakGraphCommitService.defaultMaxStagedReceipts`).
  final int? maxStagedReceipts;

  /// These options with the given fields replaced.
  BeakCommitOptions copyWith({
    BeakSavePlanPreparer? preparePlan,
    BeakSavePlanFinalizer? finalizePlan,
    BeakSaveOperationExecutor? executeOperation,
    BeakWriteBindings<Enum>? writes,
    List<BeakTreeRule>? trees,
    BeakException? Function(Object error, StackTrace stackTrace)? mapException,
    List<BeakModel>? graphOnly,
    BeakFrameworkTables? tables,
    int? maxStagedReceipts,
  }) => BeakCommitOptions(
    preparePlan: preparePlan ?? this.preparePlan,
    finalizePlan: finalizePlan ?? this.finalizePlan,
    executeOperation: executeOperation ?? this.executeOperation,
    writes: writes ?? this.writes,
    trees: trees ?? this.trees,
    mapException: mapException ?? this.mapException,
    graphOnly: graphOnly ?? this.graphOnly,
    tables: tables ?? this.tables,
    maxStagedReceipts: maxStagedReceipts ?? this.maxStagedReceipts,
  );
}
