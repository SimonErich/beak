part of '../beak_block_host.dart';

/// Typed field readers shared by the data-bound module views: each resolves
/// a bound [BeakColumn] against a [BeakRecord] by the column's key, so a view
/// never touches a raw field string.

/// The page module views fetch: the most rows a server answers with
/// ([BeakPagination.maxPerPage]). A board, transcript, inbox or plan grid that
/// matches more rows shows a note saying so (see [_withTruncationNote]) and
/// takes a `filter` to narrow what it lists.
const BeakPagination _modulePage = BeakPagination(
  perPage: BeakPagination.maxPerPage,
);

/// One page of module rows and the size of the whole result.
typedef _Rows = ({List<BeakRecord> records, int total});

/// The rows a module view drew and how many its query matched in all.
final class _ModuleRows {
  /// Wraps one build's [read] of a module query.
  const _ModuleRows(this._read);

  final BeakRead<_Rows> _read;

  /// The fetched rows, in query order; the last ones read while a read fails.
  List<BeakRecord> get records => _read.data.records;

  /// How many rows the query matched across all pages.
  int get total => _read.data.total;

  /// Why the last read failed, or null when it did not.
  BeakException? get failure => _read.failure;

  /// Reads again after a failure.
  VoidCallback get retry => _read.retry;

  /// Whether the query matched more rows than were fetched.
  bool get truncated => total > records.length;

  /// Draws [records] of [total] as read, mirroring a confirmed write before
  /// the refetch lands.
  void replace(List<BeakRecord> records, int total) =>
      _read.replace((records: records, total: total));
}

/// Runs [spec] against [dataSource], and again whenever a write to its table
/// is confirmed or [_ModuleRows.retry] is called.
_ModuleRows _useModuleRows(BeakDataSource dataSource, BeakQuerySpec spec) =>
    _ModuleRows(
      useBeakRead(
        () async => (await BeakResourceRepository(
          dataSource,
        ).query(spec)).map((page) => (records: page.items, total: page.total)),
        initial: (records: const [], total: 0),
        keys: [dataSource, spec],
        source: dataSource,
        table: spec.table,
      ),
    );

/// Runs [spec] through [dataSource] and maps each answer with [map], again
/// whenever a write to its table is confirmed, the [spec] changes by value or
/// [BeakRead.retry] is called.
///
/// A screen that builds its block tree inside `build` hands the view a new
/// block object on every rebuild; only a different query reads again.
///
/// [initial] is what the block draws until the first answer arrives. A failed
/// read keeps the previous data and reports itself through
/// [BeakRead.failure], which [_withReadFailure] draws.
BeakRead<T> _useBlockRead<T>(
  BeakDataSource dataSource,
  BeakQuerySpec spec, {
  required T initial,
  required T Function(BeakPage<BeakRecord> page) map,
}) => useBeakRead(
  () async => (await BeakResourceRepository(dataSource).query(spec)).map(map),
  initial: initial,
  keys: [dataSource, spec],
  source: dataSource,
  table: spec.table,
);

/// [view] with the failure of [read] above it and a Retry, or [view] alone.
Widget _withReadFailure(
  BuildContext context,
  BeakRead<Object?> read,
  Widget view,
) => _withFailure(context, read.failure, read.retry, view);

/// [view] with [failure] and a [retry] above it, or [view] alone when nothing
/// failed. The message is the panel's own, so an infrastructure detail never
/// reaches the screen.
Widget _withFailure(
  BuildContext context,
  BeakException? failure,
  VoidCallback? retry,
  Widget view,
) {
  if (failure == null) {
    return view;
  }
  final strings = BeakLocalizations.of(context);
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(child: OiLabel.caption(strings.errorMessage(failure))),
          if (retry != null)
            OiButton.ghost(
              size: OiButtonSize.small,
              label: strings.retry,
              onTap: retry,
            ),
        ],
      ),
      const SizedBox(height: 8),
      Flexible(child: view),
    ],
  );
}

/// [view] with a note beneath it when [rows] holds only part of the result, and
/// the failure of the last read above it.
Widget _withTruncationNote(
  BuildContext context,
  _ModuleRows rows,
  Widget view,
) {
  final Widget noted = !rows.truncated
      ? view
      : Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(child: view),
            const SizedBox(height: 8),
            OiLabel.caption(
              BeakLocalizations.of(
                context,
              ).showingFirst(rows.records.length, rows.total),
            ),
          ],
        );
  return _withFailure(context, rows.failure, rows.retry, noted);
}

/// Tells the user a write from a module view was refused, in the words the
/// rest of the panel uses for a failure.
void _reportWriteFailure(BuildContext context, BeakException error) {
  BeakOverlays(context).toast(
    BeakLocalizations.of(context).errorMessage(error),
    level: OiToastLevel.error,
  );
}

/// The string value of [column] in [record], or `null` when unbound or empty.
String? _readString(BeakRecord record, BeakColumn? column) {
  if (column == null) {
    return null;
  }
  return record[column.key]?.raw?.toString();
}

/// Whether [column]'s value in [record] is boolean `true`; `false` when
/// unbound.
bool _readBool(BeakRecord record, BeakColumn? column) =>
    column != null && record[column.key]?.raw == true;

/// The [DateTime] value of [column] in [record], parsing ISO strings, or
/// `null` when unbound or unparseable.
DateTime? _readDateTime(BeakRecord record, BeakColumn? column) {
  if (column == null) {
    return null;
  }
  return switch (record[column.key]?.raw) {
    final DateTime value => value,
    final String value => DateTime.tryParse(value),
    _ => null,
  };
}

/// The integer value of [column] in [record], or `null` when unbound.
int? _readInt(BeakRecord record, BeakColumn? column) {
  if (column == null) {
    return null;
  }
  return switch (record[column.key]?.raw) {
    final int value => value,
    final num value => value.toInt(),
    final String value => int.tryParse(value),
    _ => null,
  };
}

/// The double value of [column] in [record], or `null` when unbound.
double? _readDouble(BeakRecord record, BeakColumn? column) {
  if (column == null) {
    return null;
  }
  return switch (record[column.key]?.raw) {
    final num value => value.toDouble(),
    final String value => double.tryParse(value),
    _ => null,
  };
}
