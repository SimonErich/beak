import 'package:flutter/widgets.dart';
import 'package:obers_ui/obers_ui.dart';

import '../gabel_palette.dart';
import '../gabel_text.dart';
import '../gabel_theme_data.dart';

/// The Gabel theme for `OiButton`: 32/36/44 px, 8 px corners, a 16 px icon
/// 8 px before a medium label. Outlined buttons sit on the sheet with the
/// control border; ghost buttons take the hover wash.
OiButtonThemeData gabelButtonTheme(GabelPalette p, GabelText text) =>
    OiButtonThemeData(
      smallHeight: 32,
      mediumHeight: 36,
      largeHeight: 44,
      borderRadius: const BorderRadius.all(Radius.circular(8)),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      iconLabelPadding: const EdgeInsetsDirectional.fromSTEB(12, 0, 14, 0),
      textStyle: text(14, 20, weight: 500),
      iconSize: 16,
      iconGap: 8,
      smallIconGap: 6,
      primaryStyle: OiButtonVariantStyle(
        background: p.primary,
        foreground: p.onPrimary,
        backgroundHover: p.primaryHover,
        backgroundPressed: p.primaryPress,
      ),
      secondaryStyle: OiButtonVariantStyle(
        background: p.sheet,
        border: p.border,
        foreground: p.ink,
        backgroundHover: Color.alphaBlend(p.fillHover, p.sheet),
        backgroundPressed: Color.alphaBlend(p.fillPress, p.sheet),
      ),
      outlineStyle: OiButtonVariantStyle(
        background: p.sheet,
        border: p.border,
        foreground: p.ink,
        backgroundHover: Color.alphaBlend(p.fillHover, p.sheet),
        backgroundPressed: Color.alphaBlend(p.fillPress, p.sheet),
      ),
      ghostStyle: OiButtonVariantStyle(
        background: const Color(0x00000000),
        foreground: p.ink,
        backgroundHover: p.fillHover,
        backgroundPressed: p.fillPress,
      ),
      softStyle: OiButtonVariantStyle(
        background: p.primarySoft,
        foreground: p.primaryInk,
        backgroundHover: p.primarySoftHover,
      ),
      destructiveStyle: OiButtonVariantStyle(
        background: p.dangerFill,
        foreground: p.danger.onColor,
        backgroundHover: p.danger.hover ?? p.dangerFill,
        backgroundPressed: p.danger.pressed ?? p.danger.hover ?? p.dangerFill,
      ),
    );

/// The Gabel theme for `OiTextInput`: 36 px, the control border, and the
/// brand ink with a halo on focus.
OiTextInputThemeData gabelTextInputTheme(GabelPalette p, GabelText text) =>
    OiTextInputThemeData(
      labelStyle: text.fieldLabel,
      labelGap: 4,
      supportingGap: 6,
      multilineContentPadding: const EdgeInsets.all(12),
      textStyle: text.body,
      borderRadius: const BorderRadius.all(Radius.circular(8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      height: 36,
      borderColor: p.border,
      focusBorderColor: p.primaryInk,
      validationErrorColor: p.dangerFill,
      placeholderColor: p.subtle,
      backgroundColor: p.sheet,
      disabledBackgroundColor: p.well,
    );

/// The Gabel theme for `OiSearchTrigger`: the header search on the sheet
/// with the `shadow-xs` lift instead of a border.
OiSearchTriggerThemeData gabelSearchTriggerTheme(
  GabelPalette p,
  GabelText text,
) => OiSearchTriggerThemeData(
  height: 36,
  padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 8, 0),
  gap: 8,
  iconSize: 16,
  foreground: p.muted,
  textStyle: text.body,
  decoration: BoxDecoration(
    color: p.sheet,
    borderRadius: const BorderRadius.all(Radius.circular(8)),
    boxShadow: gabelShadowXs(p),
  ),
);

/// The Gabel theme for `OiSelect`.
OiSelectThemeData gabelSelectTheme() => const OiSelectThemeData(
  borderRadius: BorderRadius.all(Radius.circular(8)),
  itemHeight: 36,
);

/// The Gabel theme for `OiDatePickerField`.
OiDatePickerFieldThemeData gabelDatePickerFieldTheme(GabelPalette p) =>
    OiDatePickerFieldThemeData(
      borderRadius: const BorderRadius.all(Radius.circular(8)),
      iconColor: p.muted,
      clearIconColor: p.subtle,
    );
