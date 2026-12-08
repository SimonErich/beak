part of 'beak_block.dart';

/// A data-bound vertical timeline — each row becomes an event. Renders onto
/// `OiTimeline`.
final class BeakTimelineBlock extends BeakBlock {
  /// Creates a timeline over [query].
  // --8<-- [start:BeakTimelineBlockConstructor]
  const BeakTimelineBlock({
    required this.query,
    required this.titleField,
    required this.timeField,
    super.span,
  });
  // --8<-- [end:BeakTimelineBlockConstructor]

  /// The query producing one row per event.
  final BeakQuerySpec query;

  /// The field holding each event's title.
  final BeakScalarField<Object> titleField;

  /// The field holding each event's timestamp.
  final BeakScalarField<DateTime> timeField;
}
