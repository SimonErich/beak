import 'package:beak_theme_gabel/beak_theme_gabel.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:obers_ui/obers_ui.dart';

void main() {
  const teal = Color(0xFF0F7C6B);

  group('GabelPalette', () {
    test('the default palettes are the hand-tuned tokens', () {
      final light = GabelPalette.light();
      final dark = GabelPalette.dark();

      expect(light.primary, GabelLight.primary);
      expect(light.primaryInk, GabelLight.primaryInk);
      expect(light.canvas, GabelLight.canvas);
      expect(light.rail.active, GabelLight.railActive);
      expect(light.dangerInk, GabelLight.dangerInk);
      expect(dark.primary, GabelDark.primary);
      expect(dark.sheet, GabelDark.sheet);
    });

    test('brand without seeds is the hand-tuned palette', () {
      expect(GabelPalette.brand(dark: false), GabelPalette.light());
      expect(GabelPalette.brand(dark: true), GabelPalette.dark());
    });

    test('a primary seed re-brands only the brand group', () {
      final light = GabelPalette.light();
      final branded = GabelPalette.brand(dark: false, primary: teal);

      expect(branded.primary, isNot(light.primary));
      expect(branded.primaryInk, isNot(light.primaryInk));
      expect(branded.primarySoft, isNot(light.primarySoft));
      expect(branded.rail.active, isNot(light.rail.active));
      expect(branded.charts.first, isNot(light.charts.first));
      expect(branded.semantic.focus, branded.primaryInk);
      // Neutrals, the other roles and the status colors stay tuned.
      expect(branded.canvas, light.canvas);
      expect(branded.ink, light.ink);
      expect(branded.highlight, light.highlight);
      expect(branded.danger, light.danger);
      expect(branded.rail.surface, light.rail.surface);
    });

    test('the primary fill keeps a readable label in both modes', () {
      for (final dark in [false, true]) {
        final palette = GabelPalette.brand(dark: dark, primary: teal);
        final fill = palette.primary.computeLuminance();
        final label = palette.onPrimary.computeLuminance();
        final contrast =
            (fill > label ? fill + .05 : label + .05) /
            (fill > label ? label + .05 : fill + .05);

        expect(contrast, greaterThanOrEqualTo(4.5), reason: 'dark: $dark');
      }
    });

    test('dark mode lifts the primary seed onto the dark canvas', () {
      final light = GabelPalette.brand(dark: false, primary: teal);
      final dark = GabelPalette.brand(dark: true, primary: teal);

      expect(
        dark.primary.computeLuminance(),
        greaterThan(light.primary.computeLuminance()),
      );
    });

    test('a neutral seed retints surfaces and inks', () {
      final light = GabelPalette.light();
      final branded = GabelPalette.brand(
        dark: false,
        neutral: const Color(0xFF6B7A72),
      );

      expect(branded.canvas, isNot(light.canvas));
      expect(branded.ink, isNot(light.ink));
      expect(branded.primary, light.primary);
    });

    test('status seeds derive their role with hover fills', () {
      final branded = GabelPalette.brand(
        dark: false,
        danger: const Color(0xFFC2410C),
      );

      expect(branded.danger, isNot(GabelPalette.light().danger));
      expect(branded.danger.hover, isNotNull);
      expect(branded.success, GabelPalette.light().success);
    });

    test('every derived color stays inside sRGB', () {
      final palette = GabelPalette.brand(
        dark: false,
        primary: const Color(0xFF00FF66),
        highlight: const Color(0xFFFF00AA),
        neutral: const Color(0xFF3355FF),
      );
      for (final color in [
        palette.primary,
        palette.primaryInk,
        palette.primarySoft,
        palette.canvas,
        palette.highlight.soft,
        palette.rail.active,
      ]) {
        for (final channel in [color.r, color.g, color.b]) {
          expect(channel, inInclusiveRange(0, 1));
        }
      }
    });
  });

  group('GabelTheme brand colors', () {
    test('seeds reach the scheme, the components and semantic colors', () {
      final theme = GabelTheme(primary: teal);
      final palette = GabelPalette.brand(dark: false, primary: teal);

      expect(theme.light.colors.primary.base, palette.primary);
      expect(
        theme.light.components.button?.primaryStyle?.background,
        palette.primary,
      );
      expect(theme.light.semanticColors, palette.semantic);
      expect(
        theme.dark.semanticColors,
        GabelPalette.brand(dark: true, primary: teal).semantic,
      );
      expect(theme.light.colors.background, GabelLight.canvas);
    });

    test('explicit palettes are used as given', () {
      final light = GabelPalette.brand(dark: false, highlight: teal);
      final theme = GabelTheme.palettes(
        light: light,
        dark: GabelPalette.dark(),
      );

      expect(theme.light.semanticColors?.highlight, light.highlight);
      expect(theme.dark.colors.primary.base, GabelDark.primary);
    });

    test('the rail mark reads the rail colors of the theme', () {
      final theme = GabelTheme(primary: teal);

      expect(
        theme.light.resolvedSemanticColors.rail,
        GabelPalette.brand(dark: false, primary: teal).rail,
      );
      expect(const GabelRailMark('Q').letters, 'Q');
      expect(theme.light, isA<OiThemeData>());
    });
  });
}
