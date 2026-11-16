import 'package:flutter/widgets.dart';
import 'package:obers_ui/obers_ui.dart';

import '../localization/beak_localizations.dart';

/// What the top bar's help button explains: a [title] and [body] in the
/// panel's language. The dialog adds the panel's keyboard shortcuts.
final class BeakHelp {
  /// Creates the help content.
  const BeakHelp({required this.title, required this.body});

  /// The dialog's heading.
  final String title;

  /// How the panel is meant to be used, in a sentence or two.
  final String body;
}

/// The top bar's help button, opening [help] with the keyboard shortcuts.
class BeakHelpButton extends StatelessWidget {
  /// Creates the button for [help]; [searchShortcut] is the command bar's.
  const BeakHelpButton({
    required this.help,
    required this.searchShortcut,
    super.key,
  });

  /// The content of the dialog.
  final BeakHelp help;

  /// The keys that open the search, as `OiKbd` names them.
  final List<String> searchShortcut;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    return OiButton.icon(
      icon: OiIcons.circleHelp,
      label: strings.help,
      onTap: () => showOiDialog<void>(
        context,
        semanticLabel: help.title,
        builder: (context, close) => OiDialog.alert(
          label: help.title,
          title: help.title,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OiLabel.body(help.body),
              const SizedBox(height: 20),
              OiLabel.caption(strings.keyboardShortcuts),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: OiLabel.body(strings.shortcutSearch)),
                  OiKbd(keys: searchShortcut, combineKeys: true),
                ],
              ),
            ],
          ),
          onClose: close,
          actions: [OiButton.primary(label: strings.close, onTap: close)],
        ),
      ),
    );
  }
}
