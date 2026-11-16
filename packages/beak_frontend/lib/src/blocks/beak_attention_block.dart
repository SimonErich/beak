part of 'beak_block.dart';

/// What needs someone to act, most urgent first: the first [limit] records of
/// [sources] as toned rows, with their total in the header and the rest
/// summed up below.
///
/// Renders onto `OiCard` with a `BeakAttentionList`. The same sources can
/// feed the shell's attention bell (`BeakNavigation.attention`).
final class BeakAttentionBlock extends BeakBlock {
  /// Creates the block for [sources].
  const BeakAttentionBlock({
    required this.title,
    required this.sources,
    this.subtitle,
    this.link,
    this.limit = 5,
    this.emptyMessage,
    super.span,
  }) : assert(limit > 0, 'limit must be positive');

  /// The card title.
  final String title;

  /// Where the rows come from, most urgent source first.
  final List<BeakAttentionSource> sources;

  /// A muted line under the title.
  final String? subtitle;

  /// A link in the header's trailing corner.
  final BeakBlockLink? link;

  /// How many rows the card shows.
  final int limit;

  /// What the card says when nothing needs attention; defaults to the
  /// localized "All clear".
  final String? emptyMessage;
}
