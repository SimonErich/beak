import '../query/beak_summary_spec.dart';

/// Optional data-source capability for complete-population summaries.
abstract interface class BeakSummaryDataSource {
  /// Executes the summary; unsupported sources must report that explicitly.
  Future<BeakSummaryResult> summary(BeakSummarySpec spec);
}
