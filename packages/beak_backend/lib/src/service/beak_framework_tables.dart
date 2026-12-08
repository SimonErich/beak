import 'package:beak_core/beak_core.dart';
import 'package:worm/worm.dart';

import 'beak_commit_receipts_created_at_migration.dart';
import 'beak_commit_receipts_migration.dart';
import 'beak_outbox.dart';

/// Where `BeakGraphCommitService` keeps its durable receipts.
///
/// The service only ever filters on [keyColumn], so a table may carry more
/// columns (a serial id) as long as the database fills them. Name the creation
/// timestamp in [createdAtColumn] and [prune] can age receipts out.
final class BeakCommitReceiptTable {
  /// Maps the receipt fields onto [table]'s columns.
  const BeakCommitReceiptTable({
    required this.table,
    required this.keyColumn,
    required this.requestHashColumn,
    required this.requestJsonColumn,
    required this.resultJsonColumn,
    this.createdAtColumn,
  });

  /// Beak's own table, created by [BeakCommitReceiptsMigration] and given its
  /// creation timestamp by [BeakCommitReceiptsCreatedAtMigration].
  static const BeakCommitReceiptTable beak = BeakCommitReceiptTable(
    table: BeakCommitReceiptsMigration.table,
    keyColumn: 'id',
    requestHashColumn: 'request_hash',
    requestJsonColumn: 'request_json',
    resultJsonColumn: 'result_json',
    createdAtColumn: BeakCommitReceiptsCreatedAtMigration.column,
  );

  /// Table name.
  final String table;

  /// Unique text column holding the (principal, saveId) key.
  final String keyColumn;

  /// Text column holding the submitted plan's hash.
  final String requestHashColumn;

  /// Text column holding the prepared plan.
  final String requestJsonColumn;

  /// Text column holding the authoritative result.
  final String resultJsonColumn;

  /// Timestamp column holding when a receipt was first stored, or `null`
  /// when the table keeps none.
  ///
  /// The service writes it, with its own clock, whenever it inserts a
  /// receipt, so [prune] compares ages on one clock. A table without one
  /// cannot be pruned by age.
  final String? createdAtColumn;

  /// Every column the service reads or writes.
  Set<String> get columns => {
    keyColumn,
    requestHashColumn,
    requestJsonColumn,
    resultJsonColumn,
    ?createdAtColumn,
  };

  /// Deletes the receipts stored at least [olderThan] ago from this table
  /// over [adapter], and returns how many went. Nothing calls this for you.
  ///
  /// A receipt is what makes a repeated `saveId` a replay instead of a second
  /// write, so pruning ends that protection for the rows it removes. Choose
  /// [olderThan] longer than any client keeps retrying a save (days, not
  /// minutes), and run it from a job of your own, for instance from
  /// `lib/server.dart` over the host's own connection:
  ///
  /// ```dart
  /// final removed = await BeakCommitReceiptTable.beak.prune(
  ///   defaults.dataSource.adapter,
  ///   olderThan: const Duration(days: 30),
  /// );
  /// ```
  ///
  /// [now] is the clock (default: [DateTime.now]); keep it the clock the
  /// commit service stamps receipts with. Throws a
  /// [BeakConfigurationException] when the table names no [createdAtColumn]
  /// or [olderThan] is negative.
  Future<int> prune(
    DatabaseAdapter adapter, {
    required Duration olderThan,
    DateTime Function()? now,
  }) async {
    final String? createdAt = createdAtColumn;
    if (createdAt == null) {
      throw BeakConfigurationException(
        'The receipt table "$table" keeps no creation timestamp, so receipts '
        'cannot be pruned by age. Name the column in '
        'BeakCommitReceiptTable.createdAtColumn.',
      );
    }
    if (olderThan < Duration.zero) {
      throw const BeakConfigurationException(
        'The age to prune receipts at must not be negative.',
      );
    }
    final DateTime cutoff = (now ?? DateTime.now)().subtract(olderThan);
    return adapter.delete(
      DeleteDescriptor(
        table: table,
        where: ComparableField<DateTime>(createdAt).lt(cutoff.toUtc()),
      ),
    );
  }
}

/// The tables Beak's durable machinery writes to.
///
/// A host whose migrations Beak does not own (Serverpod) maps them onto its
/// own models instead of applying [BeakCommitReceiptsMigration] and
/// [BeakOutboxMigration].
final class BeakFrameworkTables {
  /// Groups the mappings; [outbox] defaults to Beak's own table.
  const BeakFrameworkTables({
    required this.receipts,
    this.outbox = BeakOutboxTable.beak,
  });

  /// Beak's own tables, created by its migrations.
  static const BeakFrameworkTables beak = BeakFrameworkTables(
    receipts: BeakCommitReceiptTable.beak,
  );

  /// The graph-commit receipt store.
  final BeakCommitReceiptTable receipts;

  /// The effect outbox, for `BeakOutbox.enqueue`, `BeakOutboxSchedule` and
  /// `BeakOutbox.prune`.
  final BeakOutboxTable outbox;
}
