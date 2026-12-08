import 'dart:async';

import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:obers_ui/obers_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../data/beak_data_changes.dart';
import '../di/beak_locator.dart';
import '../localization/beak_localizations.dart';
import 'beak_notifications_view_model.dart';

/// Binds a model's rows to the panel's notification center: which fields
/// carry the title, body, timestamp, read flag, and category. Set it on
/// [BeakPanelConfig.notifications] and a bell with an unread badge appears in
/// the shell — no per-app widget code.
///
/// The model is taken from the fields, so it is never named separately:
///
/// ```dart
/// BeakNotificationSource(
///   titleField: NotificationModel.title,
///   bodyField: NotificationModel.body,
///   timeField: NotificationModel.occurredAt,
///   readField: NotificationModel.isRead,
/// );
/// ```
final class BeakNotificationSource {
  /// Creates a notification source over the model that owns [titleField].
  ///
  /// Throws a [BeakConfigurationException] when another field belongs to a
  /// different model, or is reached through a relationship.
  BeakNotificationSource({
    required this.titleField,
    this.bodyField,
    this.timeField,
    this.readField,
    this.categoryField,
  }) {
    for (final field in [
      titleField,
      ?bodyField,
      ?timeField,
      ?readField,
      ?categoryField,
    ]) {
      if (field.path.isNotEmpty || field.model.table != model.table) {
        throw BeakConfigurationException(
          'Notification field "${field.qualifiedKey}" must be a field of '
          '${model.table} itself.',
        );
      }
    }
  }

  /// The field holding each notification's title.
  final BeakScalarField<String> titleField;

  /// The field holding the body, if any.
  final BeakScalarField<String>? bodyField;

  /// The timestamp field used to order newest-first and to date each entry.
  ///
  /// Without one the list keeps the data source's order and every entry is
  /// dated with the moment it was read. A row whose value is empty is not
  /// listed.
  final BeakScalarField<DateTime>? timeField;

  /// The boolean "read" field, if any (enables the unread badge and
  /// mark-as-read).
  final BeakScalarField<bool>? readField;

  /// The field grouping notifications into categories, if any.
  final BeakScalarField<Object>? categoryField;

  /// The model whose rows are notifications, read from [titleField].
  BeakModel get model => titleField.model;
}

/// The shell's notification bell: a badge showing the unread count that opens
/// a side sheet listing the [source]'s rows on `OiNotificationCenter`, with
/// mark-as-read writing back through the data source.
class BeakNotificationBell extends HookWidget {
  /// Creates the bell for [source].
  const BeakNotificationBell({required this.source, super.key});

  /// The notification binding.
  final BeakNotificationSource source;

  @override
  Widget build(BuildContext context) {
    final dataSource = beakDependencies(context)<BeakDataSource>();
    final viewModel = useMemoized(
      () => BeakNotificationsViewModel(source, dataSource),
      [source, dataSource],
    );
    useEffect(() => viewModel.dispose, [viewModel]);
    final revision = useBeakDataRevision(dataSource, table: source.model.table);
    useEffect(() {
      unawaited(viewModel.load());
      return null;
    }, [viewModel, revision]);

    return SignalBuilder(
      builder: (_) {
        final unread = viewModel.unread.value;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            OiButton.icon(
              icon: OiIcons.bell,
              label: BeakLocalizations.of(context).notifications,
              onTap: () => unawaited(_open(context, viewModel)),
            ),
            if (unread > 0)
              Positioned(
                right: 0,
                top: 2,
                child: IgnorePointer(child: OiBadge.counter(label: '$unread')),
              ),
          ],
        );
      },
    );
  }

  Future<void> _open(
    BuildContext context,
    BeakNotificationsViewModel viewModel,
  ) => OiSheet.showAsync<void>(
    context,
    label: BeakLocalizations.of(context).notifications,
    side: OiPanelSide.right,
    builder: (close) => _BeakNotificationPanel(viewModel: viewModel),
  );
}

/// The sheet body: renders the view model's rows and forwards mark-as-read.
class _BeakNotificationPanel extends StatelessWidget {
  const _BeakNotificationPanel({required this.viewModel});

  final BeakNotificationsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    return SizedBox(
      width: 380,
      child: SignalBuilder(
        builder: (_) {
          final records = viewModel.records.value;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (viewModel.failure.value case final BeakException failure)
                OiLabel.body(strings.errorMessage(failure)),
              Flexible(
                child: OiNotificationCenter(
                  label: strings.notifications,
                  unreadCount: viewModel.unread.value,
                  notifications: [
                    for (final record in records)
                      if (_notificationOf(record)
                          case final OiNotification entry)
                        entry,
                  ],
                  onMarkRead: (notification) =>
                      unawaited(viewModel.markRead([notification.key])),
                  onMarkAllRead: () => unawaited(viewModel.markAllRead()),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The centre's entry for [record], or `null` for a row whose time field is
  /// bound but empty: the centre dates every entry, and an invented date
  /// would be worse than leaving the row out. A source with no time field at
  /// all dates its entries with the moment they were read.
  OiNotification? _notificationOf(BeakRecord record) {
    final source = viewModel.source;
    final String? title = source.titleField.readFrom(record);
    final Object key = viewModel.idOf(record) ?? title ?? '';
    final DateTime? timestamp = switch (source.timeField) {
      final BeakScalarField<DateTime> field => field.readFrom(record),
      null => DateTime.now(),
    };
    if (timestamp == null) {
      return null;
    }
    return OiNotification(
      key: key,
      title: title ?? '',
      body: source.bodyField?.readFrom(record),
      timestamp: timestamp,
      read: !viewModel.isUnread(record),
      category: source.categoryField?.readFrom(record)?.toString(),
    );
  }
}
