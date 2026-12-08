import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

/// Points [BeakLabels.language] at the locale of the surrounding
/// [Localizations], so every model, column, relationship and enum label
/// below resolves in the language the panel is shown in.
///
/// Beak's panel routes install it. The language is written only when the
/// locale's language code changes, not on every rebuild, and before the
/// pages below build, so their labels never resolve in the previous language.
/// [BeakLabels.language] is process-wide: two panels in one process with
/// different languages share it.
class BeakLabelLanguage extends HookWidget {
  /// Applies the surrounding locale's language to [child].
  const BeakLabelLanguage({required this.child, super.key});

  /// The subtree whose labels follow the locale.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final language = Localizations.maybeLocaleOf(context)?.languageCode;
    useMemoized(() => BeakLabels.language = language, [language]);
    return child;
  }
}
