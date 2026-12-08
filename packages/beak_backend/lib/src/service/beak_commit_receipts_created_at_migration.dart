import 'package:worm/worm.dart';

import 'beak_commit_receipts_migration.dart';

/// Adds `created_at` to Beak's own receipt table, so receipts can be aged out
/// by `BeakCommitReceiptTable.prune`.
///
/// The service writes the column whenever it stores a receipt. A receipt
/// stored before this migration ran has no known age, so the migration stamps
/// it with the time it runs: it is kept at least as long as a new one.
final class BeakCommitReceiptsCreatedAtMigration extends Migration {
  /// Creates the migration; applying it remains the migration runner's job.
  const BeakCommitReceiptsCreatedAtMigration();

  /// The column holding when a receipt was first stored.
  static const String column = 'created_at';

  @override
  String get name => '20261205_000000_beak_commit_receipts_created_at';

  @override
  List<String> get dependsOn => const ['20260926_000000_beak_commit_receipts'];

  /// Adds the column unless the table has it already, so running this twice
  /// is harmless, as it is for [BeakCommitReceiptsMigration]. SQLite has no
  /// `ADD COLUMN IF NOT EXISTS`, so the live schema is asked first.
  @override
  Future<void> up(DatabaseAdapter adapter) async {
    final List<String> existing =
        (await adapter.introspectSchema())[BeakCommitReceiptsMigration.table] ??
        const [];
    if (!existing.contains(column)) {
      await adapter.executeSchema(
        const SchemaDescriptor.alterTable(
          table: BeakCommitReceiptsMigration.table,
          alterations: [
            SchemaAddColumn(
              SchemaColumn(
                name: column,
                type: ColumnType.dateTime,
                nullable: true,
              ),
            ),
          ],
        ),
      );
    }
    await adapter.update(
      UpdateDescriptor(
        table: BeakCommitReceiptsMigration.table,
        values: {column: DateTime.now().toUtc()},
        where: const Field<DateTime>(column).isNull(),
      ),
    );
  }

  @override
  Future<void> down(DatabaseAdapter adapter) => adapter.executeSchema(
    const SchemaDescriptor.alterTable(
      table: BeakCommitReceiptsMigration.table,
      alterations: [SchemaDropColumn(column)],
    ),
  );
}
