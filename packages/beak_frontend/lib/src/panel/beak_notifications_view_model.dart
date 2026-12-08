import 'package:beak_core/beak_core.dart';
import 'package:signals/signals.dart';

import '../data/beak_resource_repository.dart';
import '../state/beak_read_view_model.dart';
import '../state/beak_view_model.dart';
import 'beak_notifications.dart';

/// Owns the notification rows the bell and its sheet both show: the newest
/// page, the unread count and mark-as-read, through the repository.
final class BeakNotificationsViewModel extends BeakViewModel {
  /// Reads [source]'s model through [dataSource].
  BeakNotificationsViewModel(this.source, BeakDataSource dataSource)
    : _repository = BeakResourceRepository(dataSource);

  /// The binding of fields to notification parts.
  final BeakNotificationSource source;

  final BeakResourceRepository _repository;
  late final BeakReadViewModel<List<BeakRecord>> _read = BeakReadViewModel(
    const [],
  );
  late final Signal<BeakException?> _refusal = ownedSignal(null);
  late final ReadonlySignal<BeakException?> _failure = computed(
    () => _read.failure.value ?? _refusal.value,
  );
  late final ReadonlySignal<int> _unread = computed(
    () => _read.data.value.where(isUnread).length,
  );

  /// The notification rows, newest first when the source has a time field.
  ReadonlySignal<List<BeakRecord>> get records => _read.data;

  /// Why the last read or mark-as-read failed, or `null`.
  ReadonlySignal<BeakException?> get failure => _failure;

  /// How many rows are unread; every row counts without a read field.
  ReadonlySignal<int> get unread => _unread;

  /// Whether [record] is unread; every row is without a read field.
  bool isUnread(BeakRecord record) {
    final read = source.readField;
    return read == null || read.readFrom(record) != true;
  }

  /// The primary key of [record] in the notification model.
  Object? idOf(BeakRecord record) => source.model.primaryKeyOf(record);

  /// Reads the newest page again.
  Future<void> load() => _read.load(
    () async => (await _repository.query(
      source.model.query(
        sorts: [?source.timeField?.descending()],
        pagination: const BeakPagination(perPage: 30),
      ),
    )).map((page) => page.items),
  );

  /// Marks every unread row read.
  Future<void> markAllRead() => markRead([
    for (final record in _read.data.value)
      if (isUnread(record)) ?idOf(record),
  ]);

  /// Marks the rows with [ids] read, one write each, stopping at the first
  /// refusal, and shows the rows that were marked as read.
  Future<void> markRead(Iterable<Object> ids) async {
    final read = source.readField;
    if (read == null) return;
    final marked = <Object>{};
    BeakException? refusal;
    for (final id in ids) {
      final result = await _repository.update(
        source.model.table,
        id,
        read.writeTo(const BeakRecord(values: {}), true),
      );
      if (result case BeakErr(:final error)) {
        refusal = error;
        break;
      }
      marked.add(id);
    }
    if (isDisposed) return;
    batch(() {
      _refusal.value = refusal;
      _read.replace([
        for (final record in _read.data.value)
          marked.contains(idOf(record)) ? read.writeTo(record, true) : record,
      ]);
    });
  }

  @override
  void dispose() {
    _read.dispose();
    super.dispose();
  }
}
