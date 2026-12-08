import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:obers_ui/obers_ui.dart';

// --8<-- [start:BeakColorTheme]
/// Resolves a semantic [BeakColor] against the obers_ui theme: the one place
/// a Beak colour name becomes a swatch, a concrete colour or a badge colour.
///
/// `secondary` names the theme's `accent` swatch; `muted` has no swatch and
/// resolves to the muted text colour and the neutral badge.
extension BeakColorTheme on BeakColor {
  /// The swatch of [colors] this colour names, or `null` for [BeakColor.muted].
  OiColorSwatch? swatchOf(OiColorScheme colors) => switch (this) {
    BeakColor.primary => colors.primary,
    BeakColor.secondary => colors.accent,
    BeakColor.success => colors.success,
    BeakColor.warning => colors.warning,
    BeakColor.error => colors.error,
    BeakColor.info => colors.info,
    BeakColor.muted => null,
  };

  /// The foreground colour this name stands for in [colors]: its swatch's
  /// base, or the muted text colour.
  Color colorOf(OiColorScheme colors) =>
      swatchOf(colors)?.base ?? colors.textMuted;

  /// [colorOf] the theme of [context].
  Color resolve(BuildContext context) => colorOf(context.colors);

  /// The badge colour of the same meaning.
  OiBadgeColor get badge => switch (this) {
    BeakColor.primary => OiBadgeColor.primary,
    BeakColor.secondary => OiBadgeColor.accent,
    BeakColor.success => OiBadgeColor.success,
    BeakColor.warning => OiBadgeColor.warning,
    BeakColor.error => OiBadgeColor.error,
    BeakColor.info => OiBadgeColor.info,
    BeakColor.muted => OiBadgeColor.neutral,
  };
}
// --8<-- [end:BeakColorTheme]
