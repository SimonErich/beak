import 'package:beak_frontend/beak_frontend.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'gabel_palette.dart';
import 'gabel_theme_data.dart';

/// The official Gabel design for a Beak panel: Mona Sans and JetBrains Mono,
/// a violet brand on cool grays, hairline-ringed cards, a dark rail and an
/// icon set drawn as 1.5 px strokes.
///
/// Select it on the panel configuration. Both the light and the dark theme
/// are preconfigured, so the shell's theme toggle works unchanged:
///
/// ```dart
/// BeakPanelConfig(
///   title: 'Gabel Admin',
///   theme: GabelTheme(),
///   resources: resources,
/// )
/// ```
///
/// ## Brand colors
///
/// Pass a seed color to re-brand a group; everything else keeps the
/// hand-tuned design. Each seed is the light-mode color, and both modes are
/// derived from it in OKLCH with obers_ui's `OiBrandPalette`:
///
/// ```dart
/// GabelTheme(primary: const Color(0xFF0F7C6B))      // buttons, links, focus,
///                                                   // active rail, charts
/// GabelTheme(
///   primary: const Color(0xFF0F7C6B),
///   highlight: const Color(0xFFF4C66B),             // the featured metric
///   neutral: const Color(0xFF6B7A72),               // surfaces and inks
///   danger: const Color(0xFFC2410C),
/// )
/// ```
///
/// For full control, build the palettes yourself and adjust any group:
///
/// ```dart
/// GabelTheme.palettes(
///   light: GabelPalette.light(),
///   dark: GabelPalette.brand(dark: true, primary: brand),
/// )
/// ```
///
/// The fonts ship with this package under `packages/beak_theme_gabel/...`, so
/// the app declares none. The theme adds the fonts' SIL Open Font License
/// texts to Flutter's licence registry when the panel mounts. [licenses]
/// stays empty, because the texts are read from the package's assets when a
/// licence page opens, which [registerLicenses] arranges.
class GabelTheme extends BeakTheme {
  /// Creates the Gabel theme, re-branded by any seed that is given.
  ///
  /// [primary], [secondary] and [highlight] seed the brand roles; [neutral]
  /// tints surfaces, inks and the rail; [success], [warning] and [danger]
  /// seed the status colors.
  GabelTheme({
    Color? primary,
    Color? secondary,
    Color? highlight,
    Color? neutral,
    Color? success,
    Color? warning,
    Color? danger,
  }) : this._seeded(
         (dark) => GabelPalette.brand(
           dark: dark,
           primary: primary,
           secondary: secondary,
           highlight: highlight,
           neutral: neutral,
           success: success,
           warning: warning,
           danger: danger,
         ),
       );

  GabelTheme._seeded(GabelPalette Function(bool dark) palette)
    : this.palettes(light: palette(false), dark: palette(true));

  /// Creates the Gabel theme from explicit [light] and [dark] palettes.
  GabelTheme.palettes({required GabelPalette light, required GabelPalette dark})
    : super(light: buildGabelTheme(light), dark: buildGabelTheme(dark));

  /// The font licence texts, as (package name, asset) pairs.
  static const _licenseAssets = [
    ('Mona Sans', 'packages/beak_theme_gabel/lib/fonts/MonaSans-OFL.txt'),
    (
      'JetBrains Mono',
      'packages/beak_theme_gabel/lib/fonts/JetBrainsMono-OFL.txt',
    ),
  ];

  static bool _registered = false;

  /// Adds the OFL texts of the bundled fonts to `LicenseRegistry`, once per
  /// app no matter how many [GabelTheme]s are built or panels mounted.
  ///
  /// The texts are read from the package's assets when a licence page opens,
  /// not at startup.
  @override
  void registerLicenses() {
    super.registerLicenses();
    if (_registered) return;
    _registered = true;
    LicenseRegistry.addLicense(_fontLicenses);
  }

  /// Forgets that the licences were registered, so a test can register them
  /// again after `LicenseRegistry.reset()`.
  @visibleForTesting
  static void resetLicenseRegistrationForTesting() => _registered = false;

  static Stream<LicenseEntry> _fontLicenses() async* {
    for (final (name, asset) in _licenseAssets) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString(asset));
    }
  }
}
