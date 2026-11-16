import 'package:flutter/widgets.dart';
import 'package:obers_ui/obers_ui.dart';

/// The panel's mark at the top of the dark rail: one or two letters on a
/// 40 px tile tinted from the rail ink, the way the Gabel design shows its
/// "G".
///
/// Pass it as `BeakNavigation.leading`. Its colors come from the theme's rail,
/// so it follows a re-branded `GabelTheme`:
///
/// ```dart
/// BeakNavigation(
///   leading: GabelRailMark(
///     'Q',
///     label: 'Qatery, go to the overview',
///     onTap: () => router.go('/'),
///   ),
///   sections: sections,
/// )
/// ```
class GabelRailMark extends StatelessWidget {
  /// Creates the mark showing [letters].
  const GabelRailMark(this.letters, {this.label, this.onTap, super.key});

  /// The letters on the tile, typically the product's initial.
  final String letters;

  /// The accessible name; required for the mark to be announced as a link.
  final String? label;

  /// Opens the panel's home, when given.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final rail = context.theme.resolvedSemanticColors.rail;
    final tile = Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: rail.ink.withValues(alpha: .16),
        borderRadius: const BorderRadius.all(Radius.circular(10)),
      ),
      child: Text(
        letters,
        style: context.textTheme.h4.copyWith(
          color: rail.ink,
          fontSize: 20,
          height: 24 / 20,
          fontVariations: const [
            FontVariation('wght', 640),
            FontVariation('wdth', 106),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: onTap == null
          ? Semantics(
              label: label,
              child: ExcludeSemantics(child: tile),
            )
          : OiTappable(
              semanticLabel: label ?? letters,
              onTap: onTap,
              child: ExcludeSemantics(child: tile),
            ),
    );
  }
}
