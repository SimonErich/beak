import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:obers_ui/obers_ui.dart';

import '../localization/beak_localizations.dart';
import 'beak_attention_list.dart';
import 'beak_attention_loader.dart';

/// What an attention surface shows for [state]: a spinner while loading, the
/// failure with a retry, an all-clear row, or the rows with how many more
/// wait. The dashboard card and the top bar's bell both use it.
class BeakAttentionBody extends StatelessWidget {
  /// Creates the body of [state].
  const BeakAttentionBody({
    required this.state,
    this.emptyMessage,
    this.showActions = true,
    this.onOpen,
    super.key,
  });

  /// What has been loaded.
  final BeakAttentionState state;

  /// What the body says when nothing needs attention; defaults to the
  /// localized "All clear".
  final String? emptyMessage;

  /// Whether rows show their sources' buttons.
  final bool showActions;

  /// Called when a row opens its record.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    final rest = state.total - state.items.length;
    return switch (state) {
      BeakAttentionState(:final BeakException error) => OiEmptyState.error(
        description: strings.errorMessage(error),
        actionLabel: strings.retry,
        onAction: state.retry,
      ),
      BeakAttentionState(loading: true) => const SizedBox(
        height: 120,
        child: Center(child: OiProgress.circular(indeterminate: true)),
      ),
      BeakAttentionState(items: []) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            const BeakToneTile(icon: OiIcons.check, tone: BeakColor.success),
            const SizedBox(width: 12),
            Expanded(
              child: OiLabel.body(
                emptyMessage ?? strings.attentionAllClear,
                color: context.colors.textMuted,
              ),
            ),
          ],
        ),
      ),
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BeakAttentionList(
            items: state.items,
            showActions: showActions,
            onOpen: onOpen,
          ),
          if (rest > 0)
            Container(
              padding: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: context.colors.borderSubtle),
                ),
              ),
              child: OiLabel.caption(
                strings.attentionMore(rest),
                color: context.colors.textMuted,
              ),
            ),
        ],
      ),
    };
  }
}
