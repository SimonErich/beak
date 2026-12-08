part of 'beak_block.dart';

/// Wraps content in an elevated card with an optional header and footer.
///
/// Renders onto `OiCard`.
final class BeakCardBlock extends BeakBlock {
  /// Creates a card around [child].
  // --8<-- [start:BeakCardBlock]
  const BeakCardBlock({
    required this.child,
    this.title,
    this.subtitle,
    this.headerGapInPixels = 16,
    this.footer,
    this.link,
    super.span,
  });
  // --8<-- [end:BeakCardBlock]

  /// The card body.
  final BeakBlock child;

  /// Header title text.
  final String? title;

  /// Header subtitle text, shown under [title].
  final String? subtitle;

  /// Space after the header; ignored when no header is declared.
  final double headerGapInPixels;

  /// Footer content, separated from the body.
  final BeakBlock? footer;

  /// A link in the header's trailing corner, such as "View all" to the list
  /// the card previews.
  final BeakBlockLink? link;
}

/// A labelled link to a panel location, shown by a block's header.
final class BeakBlockLink {
  /// Creates a link reading [label] that opens [route].
  const BeakBlockLink({required this.label, required this.route});

  /// The visible link text.
  final String label;

  /// The panel location the link opens, for example `BeakRoutes.list(...)`.
  final String route;
}
