import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:obers_ui/obers_ui.dart';

import '../common/beak_color_theme.dart';
import '../formatting/beak_formatting.dart';
import '../panel/beak_routes.dart';
import '../presentation/beak_divided_column.dart';
import 'beak_attention_source.dart';

/// Attention rows separated by hairlines: a toned icon tile, the title with
/// the record's reference, a caption and an optional button that opens the
/// record.
class BeakAttentionList extends StatelessWidget {
  /// Creates the list of [items]; [onOpen] runs before a record opens, for
  /// example to close the popover the list sits in.
  const BeakAttentionList({
    required this.items,
    this.onOpen,
    this.showActions = true,
    super.key,
  });

  /// The rows to show, in order.
  final List<BeakAttentionItem> items;

  /// Called when a row opens its record.
  final VoidCallback? onOpen;

  /// Whether rows show their sources' buttons; a compact list leaves them
  /// out and opens the record when a row is tapped.
  final bool showActions;

  @override
  Widget build(BuildContext context) => BeakDividedColumn(
    children: [
      for (final item in items)
        _AttentionRow(item: item, onOpen: onOpen, showActions: showActions),
    ],
  );
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({
    required this.item,
    required this.onOpen,
    required this.showActions,
  });

  final BeakAttentionItem item;
  final VoidCallback? onOpen;
  final bool showActions;

  @override
  Widget build(BuildContext context) {
    final source = item.source;
    final formatting = BeakFormatting.of(context);
    final id = source.model.primaryKeyOf(item.record);
    final reference = source.reference?.textFrom(item.record, formatting);
    final action = showActions ? source.actionLabel : null;
    final caption = [
      for (final detail in source.details)
        detail.textFrom(item.record, formatting),
    ].where((text) => text.trim().isNotEmpty && text != formatting.emptyValue);
    void open() {
      if (id == null) return;
      onOpen?.call();
      context.go(BeakRoutes.show(source.model.table, id));
    }

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          BeakToneTile(icon: source.icon, tone: source.tone),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: source.title,
                        style: context.textTheme.bodyStrong,
                      ),
                      if (reference != null &&
                          reference != formatting.emptyValue) ...[
                        const TextSpan(text: ' · '),
                        TextSpan(
                          text: reference,
                          style: context.textTheme.code.copyWith(
                            color: context.colors.primary.dark,
                          ),
                        ),
                      ],
                    ],
                  ),
                  style: context.textTheme.body,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (caption.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  OiLabel.caption(
                    caption.join(' · '),
                    color: context.colors.textMuted,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (action case final String label) ...[
            const SizedBox(width: 12),
            OiButton.outline(
              label: label,
              size: OiButtonSize.small,
              onTap: id == null ? null : open,
            ),
          ],
        ],
      ),
    );
    if (action != null || id == null) return row;
    return OiTappable(
      semanticLabel: [source.title, ?reference].join(', '),
      onTap: open,
      child: row,
    );
  }
}

/// A 32 px rounded tile carrying [icon] in [tone]: the leading mark of an
/// attention row or a metric. Info and muted share the neutral tile, the
/// way the design draws informational rows.
class BeakToneTile extends StatelessWidget {
  /// Creates the tile.
  const BeakToneTile({required this.icon, required this.tone, super.key});

  /// The icon on the tile.
  final IconData icon;

  /// Error, warning, success, info or a neutral tone.
  final BeakColor tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Information is the quiet default of a feed, drawn like a muted item;
    // the brand tones take their swatch's dark shade to stay readable.
    final swatch = tone == BeakColor.info ? null : tone.swatchOf(colors);
    final brand = tone == BeakColor.primary || tone == BeakColor.secondary;
    final (background, foreground) = switch (swatch) {
      null => (colors.surfaceSubtle, colors.textMuted),
      final OiColorSwatch swatch => (
        swatch.light,
        brand ? swatch.dark : swatch.base,
      ),
    };
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: context.radius.lg,
      ),
      child: OiIcon.decorative(icon: icon, size: 16, color: foreground),
    );
  }
}
