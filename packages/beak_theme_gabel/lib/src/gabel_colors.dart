import 'dart:ui' show Color;

import 'package:obers_ui/obers_ui.dart';

import 'gabel_palette.dart';

// --8<-- [start:gabelSwatch]
/// A legacy swatch of one semantic role: `base` fills, `light` and `muted`
/// carry the soft surface, `dark` the ink.
OiColorSwatch _swatch(OiRoleColors role, {Color? base}) => OiColorSwatch(
  base: base ?? role.base,
  light: role.soft,
  dark: role.ink,
  muted: role.soft,
  foreground: role.onColor,
);
// --8<-- [end:gabelSwatch]

/// Maps [p] onto the slots of [base].
///
/// Status swatches use their ink as `base`, the way badges and inline text
/// read them on a soft fill. Everything the design does not name
/// (`glassBackground`, `glassBorder`) keeps its stock value.
// --8<-- [start:gabelColors]
OiColorScheme gabelColors(OiColorScheme base, GabelPalette p) => base.copyWith(
  background: p.canvas,
  surface: p.sheet,
  surfaceSubtle: p.well,
  surfaceHover: p.fillHover,
  surfaceActive: p.fillPress,
  overlay: p.scrim,
  text: p.ink,
  textSubtle: p.subtle,
  textMuted: p.muted,
  textInverse: p.onInverse,
  textOnPrimary: p.onPrimary,
  border: p.border,
  borderSubtle: p.line,
  borderFocus: p.primaryInk,
  borderError: p.dangerInk,
  primary: _swatch(p.semantic.primary),
  accent: _swatch(p.secondary),
  success: _swatch(p.success, base: p.success.ink),
  warning: _swatch(p.warning, base: p.warning.ink),
  error: _swatch(p.danger, base: p.danger.ink),
  info: _swatch(p.secondary, base: p.secondary.ink),
  chart: p.charts.categorical,
);
// --8<-- [end:gabelColors]
