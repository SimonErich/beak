import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:obers_ui/obers_ui.dart';

import '../attention/beak_attention_source.dart';
import '../panel/beak_panel_access.dart';
import '../panel/beak_panel_config.dart';
import '../presentation/beak_record_template.dart';
import '../table/beak_table_action.dart';
import 'beak_chart_data.dart';

part 'beak_accordion_block.dart';
part 'beak_alert_block.dart';
part 'beak_attention_block.dart';
part 'beak_badge_block.dart';
part 'beak_breadcrumbs_block.dart';
part 'beak_bubble_chart_block.dart';
part 'beak_calendar_block.dart';
part 'beak_candlestick_chart_block.dart';
part 'beak_card_block.dart';
part 'beak_carousel_block.dart';
part 'beak_chart_block.dart';
part 'beak_chat_block.dart';
part 'beak_column_block.dart';
part 'beak_divider_block.dart';
part 'beak_faq_block.dart';
part 'beak_field_block.dart';
part 'beak_field_group_block.dart';
part 'beak_file_manager_block.dart';
part 'beak_gallery_block.dart';
part 'beak_grid_block.dart';
part 'beak_heatmap_chart_block.dart';
part 'beak_icon_gallery_block.dart';
part 'beak_image_block.dart';
part 'beak_inbox_block.dart';
part 'beak_invoice_block.dart';
part 'beak_kanban_block.dart';
part 'beak_map_block.dart';
part 'beak_markdown_block.dart';
part 'beak_masonry_block.dart';
part 'beak_metric_block.dart';
part 'beak_pricing_block.dart';
part 'beak_profile_block.dart';
part 'beak_progress_block.dart';
part 'beak_radial_slider_block.dart';
part 'beak_rating_block.dart';
part 'beak_relation_block.dart';
part 'beak_row_block.dart';
part 'beak_section_block.dart';
part 'beak_spacer_block.dart';
part 'beak_summary_block.dart';
part 'beak_table_block.dart';
part 'beak_tabs_block.dart';
part 'beak_text_block.dart';
part 'beak_three_pane_block.dart';
part 'beak_tile_map_block.dart';
part 'beak_timeline_block.dart';
part 'beak_video_block.dart';
part 'beak_visibility_block.dart';
part 'beak_widget_block.dart';

/// A declarative, composable content node — the building block of every
/// non-CRUD Beak surface.
///
/// One sealed union drives two consumers with the same descriptors: a custom
/// page's body and an overlay's content. `BeakBlockHost` renders the union
/// exhaustively onto obers_ui widgets, so a new block type is a compile error
/// until every renderer handles it.
///
/// Blocks are pure `const` configuration — no widget code, no callbacks
/// except where an interaction is the feature (and [BeakWidgetBlock], the
/// documented raw-widget escape hatch).
///
/// ```dart
/// const body = BeakColumnBlock(
///   children: [
///     BeakTextBlock('Welcome back', variant: BeakTextVariant.h1),
///     BeakGridBlock(
///       columns: 12,
///       children: [
///         BeakCardBlock(
///           span: BeakSpan(columns: 6),
///           child: BeakTextBlock('Half width'),
///         ),
///         BeakCardBlock(
///           span: BeakSpan(columns: 6),
///           child: BeakTextBlock('Other half'),
///         ),
///       ],
///     ),
///   ],
/// );
/// ```
@immutable
// --8<-- [start:BeakBlock]
sealed class BeakBlock {
  /// Creates a block, optionally sized by [span] inside grid parents.
  const BeakBlock({this.span});

  /// Grid tracks occupied inside a [BeakGridBlock]. An expanded [BeakRowBlock]
  /// uses its columns as relative width weights instead; ignored elsewhere.
  final BeakSpan? span;
}
// --8<-- [end:BeakBlock]

/// Grid placement or relative width in an expanded [BeakRowBlock].
@immutable
final class BeakSpan {
  /// Creates a span covering [columns] × [rows] grid tracks.
  const BeakSpan({this.columns = 1, this.rows = 1})
    : assert(columns >= 1, 'columns must be >= 1'),
      assert(rows >= 1, 'rows must be >= 1');

  /// Number of grid columns covered.
  final int columns;

  /// Number of grid rows covered.
  final int rows;
}
