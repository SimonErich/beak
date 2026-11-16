import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:obers_ui/obers_ui.dart';

import '../localization/beak_localizations.dart';
import 'beak_action.dart';
import 'beak_action_button.dart';

/// Several page actions behind one labelled button: each entry keeps its
/// icon and name, so a page with many links to neighbouring lists stays
/// readable instead of turning into a row of unlabelled icons.
class BeakActionMenu extends HookWidget {
  /// Creates the menu for [actions], run with [actionContext].
  const BeakActionMenu({
    required this.actions,
    required this.actionContext,
    this.label,
    super.key,
  });

  /// The actions listed in the menu, in order.
  final List<BeakAction> actions;

  /// The context the chosen action runs in.
  final BeakActionContext actionContext;

  /// The button's label; defaults to the localized "More".
  final String? label;

  @override
  Widget build(BuildContext context) {
    final open = useState(false);
    final pending = useState(false);
    final strings = BeakLocalizations.of(context);
    final colors = context.colors;
    final menu = context.components.actionBar;
    final buttonLabel = label ?? strings.moreActions;

    Future<void> run(BeakAction action) async {
      open.value = false;
      if (pending.value) return;
      pending.value = true;
      try {
        await executeBeakAction(action: action, context: actionContext);
      } finally {
        if (context.mounted) pending.value = false;
      }
    }

    return OiPopover(
      label: buttonLabel,
      alignment: OiFloatingAlignment.bottomEnd,
      borderRadius: menu?.menuRadius,
      open: open.value,
      onClose: () => open.value = false,
      anchor: OiButton.outline(
        label: buttonLabel,
        icon: OiIcons.chevronDown,
        iconPosition: OiIconPosition.trailing,
        loading: pending.value,
        onTap: () => open.value = !open.value,
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(minWidth: menu?.menuMinWidth ?? 0),
        child: Padding(
          padding: menu?.menuPadding ?? EdgeInsets.zero,
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final action in actions)
                  OiTappable(
                    semanticLabel: beakActionLabel(action, context),
                    onTap: () => run(action),
                    clipBorderRadius:
                        menu?.menuItemRadius ?? BorderRadius.circular(4),
                    child: ExcludeSemantics(
                      child: Padding(
                        padding:
                            menu?.menuItemPadding ??
                            const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                        child: Row(
                          children: [
                            OiIcon.decorative(
                              icon: action.icon ?? OiIcons.externalLink,
                              size: 16,
                              color: colors.textMuted,
                            ),
                            SizedBox(width: menu?.menuIconGap ?? 8),
                            Flexible(
                              child: OiLabel.body(
                                beakActionLabel(action, context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
