import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';

import '../presentation/beak_record_template.dart';

/// One kind of record that needs someone to act: the records of [model]
/// matching [filter], shown as a row with an icon in [tone], a [title], the
/// record's [reference] and its [details].
///
/// A list of sources feeds both the dashboard's [BeakAttentionBlock] and the
/// shell's attention bell, most urgent source first:
///
/// ```dart
/// final attention = [
///   BeakAttentionSource(
///     model: const InvoiceModel(),
///     filter: InvoiceModel.paidAt.eq(null),
///     title: 'Invoice overdue',
///     icon: OiIcons.fileClock,
///     tone: BeakColor.error,
///     reference: BeakValueBinding.field(InvoiceModel.number),
///     details: [BeakValueBinding.field(InvoiceModel.customerName)],
///   ),
/// ];
/// ```
final class BeakAttentionSource {
  /// Creates a source of attention rows.
  const BeakAttentionSource({
    required this.model,
    required this.title,
    required this.icon,
    this.filter,
    this.sorts = const [],
    this.tone = BeakColor.warning,
    this.reference,
    this.details = const [],
    this.actionLabel,
  });

  /// The model the records come from; a row opens the record's page.
  final BeakModel model;

  /// Which records need attention.
  final BeakFilter? filter;

  /// The order within this source, most urgent first.
  final List<BeakSort> sorts;

  /// What is wrong, the same for every row of this source.
  final String title;

  /// The icon on the row's tile.
  final IconData icon;

  /// The tone of the tile: error, warning or info.
  final BeakColor tone;

  /// The record's short reference, shown in code type after the title.
  final BeakValueBinding<Object>? reference;

  /// Supporting values, joined into one caption line.
  final List<BeakValueBinding<Object>> details;

  /// The label of the row's button; without one the row has no button and
  /// opens the record when tapped.
  final String? actionLabel;

  /// The fields the row reads, so their relations load with the records.
  List<BeakFieldRef<Object>> get dependencies => [
    for (final binding in [?reference, ...details]) ...[
      ...binding.dependencies,
      ?binding.field,
    ],
  ];
}

/// One record of a [BeakAttentionSource].
final class BeakAttentionItem {
  /// Creates the row of [record] from [source].
  const BeakAttentionItem({required this.source, required this.record});

  /// Where the record comes from and how its row reads.
  final BeakAttentionSource source;

  /// The record that needs attention.
  final BeakRecord record;
}
