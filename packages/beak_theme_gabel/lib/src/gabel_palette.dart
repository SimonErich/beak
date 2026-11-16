import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:obers_ui/obers_ui.dart';

import 'tokens/gabel_dark.dart';
import 'tokens/gabel_light.dart';

/// Every Gabel color of one brightness, grouped the obers_ui way.
///
/// [semantic] carries the surfaces, inks, brand roles, rail, charts and focus
/// colors as an [OiSemanticColors]; the theme installs it as
/// `OiThemeData.semanticColors`. The three status roles obers_ui's brand
/// engine does not derive sit beside it.
///
/// [GabelPalette.light] and [GabelPalette.dark] are the hand-tuned design.
/// [GabelPalette.brand] re-derives only the groups whose seed color is given,
/// so `primary: teal` changes buttons, links, focus, the active rail item and
/// the sequential chart ramp, and leaves the tuned neutrals alone.
@immutable
final class GabelPalette {
  /// Creates a palette from explicit groups.
  const GabelPalette({
    required this.dark,
    required this.semantic,
    required this.success,
    required this.warning,
    required this.danger,
  });

  /// The hand-tuned light palette.
  factory GabelPalette.light() => _standard(dark: false);

  /// The hand-tuned dark palette.
  factory GabelPalette.dark() => _standard(dark: true);

  /// The hand-tuned palette of [dark] or light mode, with every group whose
  /// seed is given re-derived from it in OKLCH.
  ///
  /// [primary], [secondary] and [highlight] seed the brand roles; [neutral]
  /// tints the surfaces, inks, info and rail; [success], [warning] and
  /// [danger] seed the status roles. A seed is the light-mode color: in dark
  /// mode the primary seed is lifted the way the design lifts its violet, so
  /// one value works for both.
  factory GabelPalette.brand({
    required bool dark,
    Color? primary,
    Color? secondary,
    Color? highlight,
    Color? neutral,
    Color? success,
    Color? warning,
    Color? danger,
  }) {
    final base = _standard(dark: dark);
    final seeds = [primary, secondary, highlight, neutral];
    if (seeds.every((seed) => seed == null) &&
        success == null &&
        warning == null &&
        danger == null) {
      return base;
    }
    final brightness = dark ? Brightness.dark : Brightness.light;
    final derived = OiBrandPalette.derive(
      primary: _primarySeed(primary, dark),
      secondary: _seed(secondary, _secondarySeed),
      highlight: _seed(highlight, _highlightSeed),
      tint: _seed(neutral, _neutralSeed),
      brightness: brightness,
    );
    final s = base.semantic;
    final rail = s.rail;
    return GabelPalette(
      dark: dark,
      semantic: s.copyWith(
        primary: primary == null ? null : _clipRole(derived.primary),
        secondary: secondary == null
            ? null
            : _clipRole(derived.secondary).copyWith(
                hover: s.secondary.hover,
                pressed: s.secondary.pressed,
              ),
        highlight: highlight == null ? null : _clipRole(derived.highlight),
        surfaces: neutral == null ? null : _clipSurfaces(derived.surfaces),
        inks: neutral == null ? null : _clipInks(derived.inks),
        info: neutral == null
            ? null
            : s.info.copyWith(
                base: _clip(derived.infoColor),
                soft: _clip(derived.infoSoft),
              ),
        rail: rail.copyWith(
          surface: neutral == null ? null : _clip(derived.rail.surface),
          ink: neutral == null ? null : _clip(derived.rail.ink),
          active: primary == null ? null : _clip(derived.rail.active),
          onActive: primary == null ? null : _clip(derived.rail.onActive),
          badge: highlight == null ? null : _clip(derived.rail.badge),
          onBadge: highlight == null ? null : _clip(derived.rail.onBadge),
        ),
        charts: s.charts.copyWith(
          first: primary == null ? null : _clip(derived.charts.first),
          second: highlight == null ? null : _clip(derived.charts.second),
          third: secondary == null ? null : _clip(derived.charts.third),
          positive: primary == null ? null : _clip(derived.charts.positive),
          sequential: primary == null
              ? null
              : _clipRamp(derived.charts.sequential),
        ),
        focus: primary == null ? null : _clip(derived.focus),
        focusHalo: primary == null ? null : _clip(derived.focusHalo),
      ),
      success: success == null ? base.success : _statusRole(success, dark),
      warning: warning == null ? base.warning : _statusRole(warning, dark),
      danger: danger == null ? base.danger : _statusRole(danger, dark),
    );
  }

  /// Whether this is the dark palette.
  final bool dark;

  /// Surfaces, inks, brand roles, rail, charts and focus.
  final OiSemanticColors semantic;

  /// Positive states.
  final OiRoleColors success;

  /// Caution and capacity warnings.
  final OiRoleColors warning;

  /// Errors and destructive actions.
  final OiRoleColors danger;

  /// The brightness of this palette.
  Brightness get brightness => dark ? Brightness.dark : Brightness.light;

  // Surfaces.

  /// The page background.
  Color get canvas => semantic.surfaces.canvas;

  /// Panels, cards and inputs.
  Color get sheet => semantic.surfaces.sheet;

  /// A recessed surface, such as a segmented control track or an icon tile.
  Color get well => semantic.surfaces.well;

  /// Popovers and menus.
  Color get overlay => semantic.surfaces.overlaySurface;

  /// Hairlines.
  Color get line => semantic.surfaces.line;

  /// Stronger dividers, grid lines and connectors.
  Color get lineStrong => semantic.surfaces.lineStrong;

  /// The border of a control.
  Color get border => semantic.surfaces.border;

  /// The translucent wash of a hovered row or ghost button.
  Color get fillHover => semantic.surfaces.hoverWash;

  /// The translucent wash of a pressed row or ghost button.
  Color get fillPress => semantic.surfaces.pressedWash;

  /// The backdrop behind dialogs and sheets.
  Color get scrim => semantic.surfaces.scrim;

  /// Toasts and the bulk bar.
  Color get inverse => semantic.surfaces.inverse;

  // Inks.

  /// The default text color.
  Color get ink => semantic.inks.primary;

  /// Secondary text.
  Color get muted => semantic.inks.muted;

  /// Tertiary text and placeholders.
  Color get subtle => semantic.inks.subtle;

  /// Text on [inverse].
  Color get onInverse => semantic.inks.onInverse;

  /// Secondary text on [inverse].
  Color get inverseMuted => semantic.inks.inverseMuted;

  // Brand.

  /// The brand fill.
  Color get primary => semantic.primary.base;

  /// The hovered brand fill.
  Color get primaryHover => semantic.primary.hover ?? primary;

  /// The pressed brand fill.
  Color get primaryPress => semantic.primary.pressed ?? primary;

  /// Text on a [primary] fill.
  Color get onPrimary => semantic.primary.onColor;

  /// The brand color as text, link or icon.
  Color get primaryInk => semantic.primary.ink;

  /// The soft brand fill.
  Color get primarySoft => semantic.primary.soft;

  /// The hovered soft brand fill.
  Color get primarySoftHover => semantic.primary.softHover ?? primarySoft;

  /// The translucent halo around a focused input.
  Color get focusHalo => semantic.focusHalo ?? primarySoft;

  /// The secondary role, also used for info and avatars.
  OiRoleColors get secondary => semantic.secondary;

  /// The warm highlight role, used for the featured metric.
  OiRoleColors get highlight => semantic.highlight;

  /// The neutral info role.
  OiRoleColors get info => semantic.info;

  /// The dark navigation rail.
  OiRailColors get rail => semantic.rail;

  /// The chart series and scales.
  OiChartColors get charts => semantic.charts;

  // Status shortcuts the components read most.

  /// The error fill and border.
  Color get dangerFill => danger.base;

  /// The error color as text.
  Color get dangerInk => danger.ink;

  /// The soft error fill.
  Color get dangerSoft => danger.soft;

  /// [light] in light mode, [night] in dark mode.
  Color pick(Color light, Color night) => dark ? night : light;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GabelPalette &&
          other.dark == dark &&
          other.semantic == semantic &&
          other.success == success &&
          other.warning == warning &&
          other.danger == danger;

  @override
  int get hashCode => Object.hash(dark, semantic, success, warning, danger);
}

// The seeds the hand-tuned design was drawn from, in OKLCH.
const _primarySeedLight = OiOklch(lightness: .525, chroma: .118, hue: 283);
const _secondarySeed = OiOklch(lightness: .8, chroma: .058, hue: 222);
const _highlightSeed = OiOklch(lightness: .87, chroma: .078, hue: 76);
const _neutralSeed = OiOklch(lightness: .5, chroma: .03, hue: 280);

OiOklch _seed(Color? color, OiOklch fallback) =>
    color == null ? fallback : OiOklch.fromColor(color);

/// The primary seed of one mode. Dark mode lifts it to the design's dark
/// violet relation (0.525 → 0.765 lightness, chroma × 0.72), so a single
/// brand color reads on both canvases.
OiOklch _primarySeed(Color? color, bool dark) {
  final seed = _seed(color, _primarySeedLight);
  if (!dark) return seed;
  return OiOklch(
    lightness: math.max(seed.lightness, .765),
    chroma: seed.chroma * .72,
    hue: seed.hue,
    alpha: seed.alpha,
  );
}

/// A status role from one seed: the primary recipe, which also yields the
/// hover and press fills a destructive button needs.
OiRoleColors _statusRole(Color seed, bool dark) => _clipRole(
  OiBrandPalette.derive(
    primary: _primarySeed(seed, dark),
    secondary: _secondarySeed,
    highlight: _highlightSeed,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).primary,
);

/// Clips a derived extended-sRGB color at the display boundary.
Color _clip(Color color) => Color.from(
  alpha: color.a.clamp(0, 1),
  red: color.r.clamp(0, 1),
  green: color.g.clamp(0, 1),
  blue: color.b.clamp(0, 1),
);

Color? _clipOrNull(Color? color) => color == null ? null : _clip(color);

OiRoleColors _clipRole(OiRoleColors role) => OiRoleColors(
  base: _clip(role.base),
  onColor: _clip(role.onColor),
  ink: _clip(role.ink),
  soft: _clip(role.soft),
  hover: _clipOrNull(role.hover),
  pressed: _clipOrNull(role.pressed),
  softHover: _clipOrNull(role.softHover),
);

OiSurfaceColors _clipSurfaces(OiSurfaceColors s) => OiSurfaceColors(
  canvas: _clip(s.canvas),
  sheet: _clip(s.sheet),
  well: _clip(s.well),
  overlaySurface: _clip(s.overlaySurface),
  line: _clip(s.line),
  lineStrong: _clip(s.lineStrong),
  border: _clip(s.border),
  hoverWash: _clip(s.hoverWash),
  pressedWash: _clip(s.pressedWash),
  scrim: _clip(s.scrim),
  inverse: _clip(s.inverse),
);

OiInkColors _clipInks(OiInkColors i) => OiInkColors(
  primary: _clip(i.primary),
  muted: _clip(i.muted),
  subtle: _clip(i.subtle),
  onInverse: _clip(i.onInverse),
  inverseMuted: _clip(i.inverseMuted),
);

OiColorRamp _clipRamp(OiColorRamp r) => OiColorRamp(
  first: _clip(r.first),
  second: _clip(r.second),
  third: _clip(r.third),
  fourth: _clip(r.fourth),
  fifth: _clip(r.fifth),
  sixth: _clip(r.sixth),
);

GabelPalette _standard({required bool dark}) {
  Color t(Color light, Color night) => dark ? night : light;
  return GabelPalette(
    dark: dark,
    semantic: OiSemanticColors(
      surfaces: OiSurfaceColors(
        canvas: t(GabelLight.canvas, GabelDark.canvas),
        sheet: t(GabelLight.sheet, GabelDark.sheet),
        well: t(GabelLight.well, GabelDark.well),
        overlaySurface: t(GabelLight.overlay, GabelDark.overlay),
        line: t(GabelLight.line, GabelDark.line),
        lineStrong: t(GabelLight.lineStrong, GabelDark.lineStrong),
        border: t(GabelLight.border, GabelDark.border),
        hoverWash: t(GabelLight.fillHover, GabelDark.fillHover),
        pressedWash: t(GabelLight.fillPress, GabelDark.fillPress),
        scrim: t(GabelLight.scrim, GabelDark.scrim),
        inverse: t(GabelLight.inverse, GabelDark.inverse),
      ),
      inks: OiInkColors(
        primary: t(GabelLight.ink, GabelDark.ink),
        muted: t(GabelLight.inkMuted, GabelDark.inkMuted),
        subtle: t(GabelLight.inkSubtle, GabelDark.inkSubtle),
        onInverse: t(GabelLight.onInverse, GabelDark.onInverse),
        inverseMuted: t(GabelLight.inverseMuted, GabelDark.inverseMuted),
      ),
      primary: OiRoleColors(
        base: t(GabelLight.primary, GabelDark.primary),
        onColor: t(GabelLight.onPrimary, GabelDark.onPrimary),
        ink: t(GabelLight.primaryInk, GabelDark.primaryInk),
        soft: t(GabelLight.primarySoft, GabelDark.primarySoft),
        hover: t(GabelLight.primaryHover, GabelDark.primaryHover),
        pressed: t(GabelLight.primaryPress, GabelDark.primaryPress),
        softHover: t(GabelLight.primarySoftHover, GabelDark.primarySoftHover),
      ),
      secondary: OiRoleColors(
        base: t(GabelLight.secondary, GabelDark.secondary),
        onColor: t(GabelLight.onSecondary, GabelDark.onSecondary),
        ink: t(GabelLight.secondaryInk, GabelDark.secondaryInk),
        soft: t(GabelLight.secondarySoft, GabelDark.secondarySoft),
      ),
      highlight: OiRoleColors(
        base: t(GabelLight.highlight, GabelDark.highlight),
        onColor: t(GabelLight.onHighlight, GabelDark.onHighlight),
        ink: t(GabelLight.highlightInk, GabelDark.highlightInk),
        soft: t(GabelLight.highlightSoft, GabelDark.highlightSoft),
      ),
      info: OiRoleColors(
        base: t(GabelLight.info, GabelDark.info),
        onColor: t(GabelLight.onInverse, GabelDark.onInverse),
        ink: t(GabelLight.inkMuted, GabelDark.inkMuted),
        soft: t(GabelLight.infoSoft, GabelDark.infoSoft),
      ),
      rail: OiRailColors(
        surface: t(GabelLight.railSurface, GabelDark.railSurface),
        ink: t(GabelLight.railInk, GabelDark.railInk),
        hoverWash: t(GabelLight.railHover, GabelDark.railHover),
        line: t(GabelLight.railLine, GabelDark.railLine),
        active: t(GabelLight.railActive, GabelDark.railActive),
        onActive: t(GabelLight.onRailActive, GabelDark.onRailActive),
        badge: t(GabelLight.highlight, GabelDark.highlight),
        onBadge: t(GabelLight.onHighlight, GabelDark.onHighlight),
      ),
      charts: OiChartColors(
        first: t(GabelLight.chart1, GabelDark.chart1),
        second: t(GabelLight.chart2, GabelDark.chart2),
        third: t(GabelLight.chart3, GabelDark.chart3),
        fourth: t(GabelLight.chart4, GabelDark.chart4),
        fifth: t(GabelLight.chart5, GabelDark.chart5),
        sixth: t(GabelLight.chart6, GabelDark.chart6),
        muted: t(GabelLight.chartMuted, GabelDark.chartMuted),
        positive: t(GabelLight.chartDivPos, GabelDark.chartDivPos),
        middle: t(GabelLight.chartDivMid, GabelDark.chartDivMid),
        negative: t(GabelLight.chartDivNeg, GabelDark.chartDivNeg),
        sequential: OiColorRamp(
          first: t(GabelLight.chartSeq1, GabelDark.chartSeq1),
          second: t(GabelLight.chartSeq2, GabelDark.chartSeq2),
          third: t(GabelLight.chartSeq3, GabelDark.chartSeq3),
          fourth: t(GabelLight.chartSeq4, GabelDark.chartSeq4),
          fifth: t(GabelLight.chartSeq5, GabelDark.chartSeq5),
          sixth: t(GabelLight.chartSeq6, GabelDark.chartSeq6),
        ),
      ),
      focus: t(GabelLight.primaryInk, GabelDark.primaryInk),
      focusHalo: t(GabelLight.focusHalo, GabelDark.focusHalo),
    ),
    success: OiRoleColors(
      base: t(GabelLight.success, GabelDark.success),
      onColor: t(GabelLight.onSuccess, GabelDark.onSuccess),
      ink: t(GabelLight.successInk, GabelDark.successInk),
      soft: t(GabelLight.successSoft, GabelDark.successSoft),
    ),
    warning: OiRoleColors(
      base: t(GabelLight.warning, GabelDark.warning),
      onColor: t(GabelLight.onWarning, GabelDark.onWarning),
      ink: t(GabelLight.warningInk, GabelDark.warningInk),
      soft: t(GabelLight.warningSoft, GabelDark.warningSoft),
    ),
    danger: OiRoleColors(
      base: t(GabelLight.danger, GabelDark.danger),
      onColor: t(GabelLight.onDanger, GabelDark.onDanger),
      ink: t(GabelLight.dangerInk, GabelDark.dangerInk),
      soft: t(GabelLight.dangerSoft, GabelDark.dangerSoft),
      hover: t(GabelLight.dangerHover, GabelDark.dangerHover),
    ),
  );
}
