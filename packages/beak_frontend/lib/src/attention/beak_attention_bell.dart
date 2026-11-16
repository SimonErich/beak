import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:obers_ui/obers_ui.dart';

import '../localization/beak_localizations.dart';
import 'beak_attention_body.dart';
import 'beak_attention_loader.dart';
import 'beak_attention_source.dart';

/// The top bar's bell: how many records need attention as a badge, and the
/// first of them in a popover.
class BeakAttentionBell extends HookWidget {
  /// Creates the bell for [sources].
  const BeakAttentionBell({required this.sources, super.key});

  /// Where the rows come from, most urgent source first.
  final List<BeakAttentionSource> sources;

  /// How many rows the popover lists.
  static const limit = 8;

  /// The width of the popover.
  static const panelWidthInPixels = 400.0;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    final open = useState(false);
    final state = useBeakAttention(context, sources, limit: limit);
    final label = strings.attentionBell(state.total);
    return OiPopover(
      label: strings.attentionTitle,
      alignment: OiFloatingAlignment.bottomEnd,
      borderRadius: context.radius.xl,
      open: open.value,
      onClose: () => open.value = false,
      anchor: Stack(
        clipBehavior: Clip.none,
        children: [
          OiButton.icon(
            icon: OiIcons.bell,
            label: label,
            onTap: () => open.value = !open.value,
          ),
          if (state.total > 0)
            PositionedDirectional(
              top: 2,
              end: 0,
              child: IgnorePointer(child: _CountBadge(state.total)),
            ),
        ],
      ),
      content: SizedBox(
        width: panelWidthInPixels,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: OiLabel.h4(strings.attentionTitle),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: BeakAttentionBody(
                  state: state,
                  showActions: false,
                  onOpen: () => open.value = false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The count on the bell: a small brand pill ringed in the canvas color.
class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.primary.base,
        borderRadius: context.radius.sm,
        border: Border.all(color: colors.background, width: 2),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: context.textTheme.tiny.copyWith(
          color: colors.textOnPrimary,
          fontWeight: FontWeight.w600,
          height: 1,
        ),
      ),
    );
  }
}
