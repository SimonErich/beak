import 'package:flutter/widgets.dart';
import 'package:obers_ui/obers_ui.dart';

import '../gabel_palette.dart';
import '../gabel_text.dart';
import '../gabel_theme_data.dart';

/// The Gabel theme for `OiCard`: a 14 px sheet on the hairline sheet shadow,
/// 24 px of padding and a 16/24 title over a muted subtitle.
OiCardThemeData gabelCardTheme(GabelPalette p) => OiCardThemeData(
  headerAlignment: CrossAxisAlignment.start,
  subtitleGap: 2,
  borderRadius: const BorderRadius.all(Radius.circular(14)),
  padding: const EdgeInsets.all(24),
  backgroundColor: p.sheet,
  borderColor: const Color(0x00000000),
  borderWidth: 0,
  shadow: gabelSheetShadow(p),
);

/// The Gabel theme for `OiTable`: a 40 px caption-role header and 56 px rows
/// that take the translucent hover wash.
OiTableThemeData gabelTableTheme(GabelPalette p, GabelText text) =>
    OiTableThemeData(
      rowBorderRadius: const BorderRadius.all(Radius.circular(4)),
      headerHeight: 40,
      rowHeight: 56,
      headerBackground: p.sheet,
      borderColor: p.line,
      selectedBackground: p.primarySoft,
      hoverBackground: p.fillHover,
      headerTextStyle: text(
        12,
        16,
        weight: 500,
        tracking: .12,
        foreground: p.muted,
      ),
      cellTextStyle: text.body,
      cellPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );

/// The Gabel theme for `OiCapacity`.
OiCapacityThemeData gabelCapacityTheme(GabelPalette p, GabelText text) =>
    OiCapacityThemeData(
      warningGap: 2,
      columnGap: 12,
      trackRadius: 2,
      stripeColor: p.lineStrong,
      labelStyle: text.tabular(text.body),
      valueStyle: text.tabular(text.body),
      valueWidth: 68,
      warningIcon: OiIcons.triangleAlert,
      alignWarningWithTrack: true,
    );

/// The Gabel theme for `OiBulkBar`: the inverse surface with translucent
/// actions.
OiBulkBarThemeData gabelBulkBarTheme(GabelPalette p, GabelText text) {
  final on = p.onInverse;
  return OiBulkBarThemeData(
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
    borderRadius: const BorderRadius.all(Radius.circular(10)),
    labelStyle: text(14, 20, weight: 500, foreground: on),
    compactSeparator: true,
    actionStyle: OiButtonVariantStyle(
      background: on.withValues(alpha: .12),
      foreground: on,
      backgroundHover: on.withValues(alpha: .18),
      backgroundPressed: on.withValues(alpha: .24),
    ),
    destructiveActionStyle: OiButtonVariantStyle(
      background: on.withValues(alpha: .12),
      // The inverse surface flips the mode: the light soft fill reads on the
      // dark inverse, the dark text color on the light one.
      foreground: p.dark ? p.danger.onColor : p.dangerSoft,
      backgroundHover: on.withValues(alpha: .18),
      backgroundPressed: on.withValues(alpha: .24),
    ),
  );
}

/// The Gabel theme for `OiActionBar`.
OiActionBarThemeData gabelActionBarTheme() => const OiActionBarThemeData(
  menuMinWidth: 232,
  menuIconGap: 10,
  menuRadius: BorderRadius.all(Radius.circular(10)),
  menuItemRadius: BorderRadius.all(Radius.circular(8)),
  menuPadding: EdgeInsets.all(4),
  menuItemPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
);

/// The Gabel theme for `OiPagination`.
OiPaginationThemeData gabelPaginationTheme(GabelPalette p, GabelText text) =>
    OiPaginationThemeData(
      distributed: true,
      showFirstLast: false,
      siblingCount: 2,
      activeBackground: p.primarySoft,
      activeForeground: p.primaryInk,
      buttonRadius: const BorderRadius.all(Radius.circular(8)),
      buttonSize: 32,
      buttonSpacing: 2,
      perPageWidth: 72,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      labelStyle: text.tabular(text.body.copyWith(color: p.muted)),
      pageStyle: text.tabular(text.body),
      activePageStyle: text.tabular(text(14, 20, weight: 500)),
    );
