import 'package:flutter/painting.dart';
import 'package:obers_ui/obers_ui.dart';

import 'components/gabel_components.dart';
import 'gabel_colors.dart';
import 'gabel_fonts.dart';
import 'gabel_palette.dart';
import 'gabel_text.dart';

/// The Gabel design in the colors of [p], entirely through obers_ui's public
/// theme contract.
///
/// [p] is also installed as `semanticColors`, so a widget that reads
/// `context.theme.resolvedSemanticColors` sees the same surfaces, roles and
/// rail as the component themes.
OiThemeData buildGabelTheme(GabelPalette p) {
  final text = GabelText(p);
  // --8<-- [start:gabelBase]
  final base = p.dark
      ? OiThemeData.dark(
          fontFamily: gabelSansFamily,
          monoFontFamily: gabelMonoFamily,
        )
      : OiThemeData.light(
          fontFamily: gabelSansFamily,
          monoFontFamily: gabelMonoFamily,
        );
  // --8<-- [end:gabelBase]
  return base.copyWith(
    colors: gabelColors(base.colors, p),
    semanticColors: p.semantic,
    shadows: base.shadows.copyWith(lg: gabelFloatShadow(p)),
    decoration: base.decoration.copyWith(
      defaultBorder: base.decoration.defaultBorder.copyWith(color: p.border),
      focusBorder: base.decoration.focusBorder.copyWith(color: p.primaryInk),
      errorBorder: base.decoration.errorBorder.copyWith(color: p.dangerFill),
    ),
    textTheme: text.apply(base.textTheme),
    radius: const OiRadiusScale(
      none: BorderRadius.zero,
      xs: BorderRadius.all(Radius.circular(4)),
      sm: BorderRadius.all(Radius.circular(6)),
      md: BorderRadius.all(Radius.circular(8)),
      lg: BorderRadius.all(Radius.circular(10)),
      xl: BorderRadius.all(Radius.circular(14)),
      full: BorderRadius.all(Radius.circular(9999)),
    ),
    componentSizes: const OiComponentSizeScale(
      small: 32,
      medium: 36,
      large: 44,
    ),
    animations: const OiAnimationConfig(
      fast: Duration(milliseconds: 120),
      normal: Duration(milliseconds: 200),
      slow: Duration(milliseconds: 320),
      reducedMotion: false,
    ),
    components: gabelComponents(p, text),
  );
}

/// The design's `shadow-xs`: the lift of a selected sidebar item, the header
/// search and a selected segment.
List<BoxShadow> gabelShadowXs(GabelPalette p) => [
  BoxShadow(
    color: p.dark ? const Color(0x66000000) : _ink(p, 0x0F),
    offset: const Offset(0, 1),
    blurRadius: 2,
  ),
];

/// The design's `shadow-sheet`: a hairline ring and a soft drop under every
/// card.
List<BoxShadow> gabelSheetShadow(GabelPalette p) => p.dark
    ? const [
        BoxShadow(color: Color(0x0DFFFFFF), spreadRadius: 1),
        BoxShadow(
          color: Color(0x66000000),
          offset: Offset(0, 1),
          blurRadius: 2,
        ),
      ]
    : [
        BoxShadow(color: _ink(p, 0x0E), spreadRadius: 1),
        BoxShadow(
          color: _ink(p, 0x0A),
          offset: const Offset(0, 1),
          blurRadius: 2,
        ),
        BoxShadow(
          color: _ink(p, 0x12),
          offset: const Offset(0, 3),
          blurRadius: 8,
          spreadRadius: -4,
        ),
      ];

/// The design's `shadow-float`: menus, popovers, the command palette.
List<BoxShadow> gabelFloatShadow(GabelPalette p) => p.dark
    ? const [
        BoxShadow(color: Color(0x17FFFFFF), spreadRadius: 1),
        BoxShadow(
          color: Color(0xB3000000),
          offset: Offset(0, 18),
          blurRadius: 36,
          spreadRadius: -12,
        ),
      ]
    : [
        BoxShadow(color: _ink(p, 0x12), spreadRadius: 1),
        BoxShadow(
          color: _ink(p, 0x14),
          offset: const Offset(0, 4),
          blurRadius: 8,
          spreadRadius: -2,
        ),
        BoxShadow(
          color: _ink(p, 0x38),
          offset: const Offset(0, 18),
          blurRadius: 36,
          spreadRadius: -12,
        ),
      ];

/// The palette's ink at [alpha]: light shadows take the hue of the neutrals,
/// so a re-tinted palette tints them too.
Color _ink(GabelPalette p, int alpha) => p.ink.withAlpha(alpha);
