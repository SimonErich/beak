part of '../beak_block_host.dart';

/// Loads a [BeakAttentionBlock]'s sources and renders their first rows, the
/// total as a badge beside the title and the remainder in the footer.
class _BeakAttentionBlockView extends HookWidget {
  const _BeakAttentionBlockView({required this.block});

  final BeakAttentionBlock block;

  @override
  Widget build(BuildContext context) {
    final state = useBeakAttention(context, block.sources, limit: block.limit);
    return OiCard(
      headerGap: 8,
      title: Row(
        children: [
          Flexible(child: OiLabel.h4(block.title)),
          if (state.total > 0) ...[
            const SizedBox(width: 8),
            OiBadge.soft(
              label: '${state.total}',
              color: OiBadgeColor.error,
              size: OiBadgeSize.small,
            ),
          ],
        ],
      ),
      subtitle: switch (block.subtitle) {
        final String subtitle => OiLabel.body(
          subtitle,
          color: context.colors.textMuted,
        ),
        null => null,
      },
      trailing: switch (block.link) {
        final BeakBlockLink link => _BlockLink(link),
        null => null,
      },
      child: BeakAttentionBody(state: state, emptyMessage: block.emptyMessage),
    );
  }
}
