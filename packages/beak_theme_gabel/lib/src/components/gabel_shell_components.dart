import 'package:flutter/widgets.dart';
import 'package:obers_ui/obers_ui.dart';

import '../gabel_icons.dart';
import '../gabel_palette.dart';
import '../gabel_text.dart';
import '../gabel_theme_data.dart';

/// The Gabel theme for `OiSheet`.
OiSheetThemeData gabelSheetTheme(GabelPalette p) => OiSheetThemeData(
  inset: const EdgeInsets.all(8),
  borderRadius: const BorderRadius.all(Radius.circular(14)),
  barrierColor: p.scrim,
);

// --8<-- [start:gabelIconTheme]
/// The Gabel theme for every icon.
OiIconThemeData gabelIconTheme() =>
    OiIconThemeData(sources: gabelIconSources, size: 18);
// --8<-- [end:gabelIconTheme]

/// The Gabel theme for `OiAppShell`: a borderless 64 px top bar on the
/// canvas, the page title in medium ink and breadcrumb links in muted ink.
OiAppShellThemeData gabelAppShellTheme(GabelPalette p, GabelText text) =>
    OiAppShellThemeData(
      breadcrumbLinkStyle: text(14, 20, foreground: p.muted),
      breadcrumbSeparatorIcon: OiIcons.chevronRight,
      breadcrumbSpacing: 8,
      topBarHeight: 64,
      primaryNavigationWidth: 64,
      searchMaxWidth: 360,
      actionSpacing: 12,
      titleStyle: text(14, 20, weight: 500),
      topBarPadding: const EdgeInsets.symmetric(horizontal: 32),
      backgroundColor: p.canvas,
      borderColor: const Color(0x00000000),
    );

/// The Gabel theme for `OiNavigationRail`: the dark 64 px rail with 40 px
/// rounded items and a soft brand tile on the active one.
OiNavigationRailThemeData gabelNavigationRailTheme(GabelPalette p) =>
    OiNavigationRailThemeData(
      width: 64,
      itemWidth: 40,
      itemHeight: 40,
      iconSize: 20,
      itemSpacing: 4,
      itemPadding: EdgeInsets.zero,
      borderWidth: 0,
      indicatorShape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      backgroundColor: p.rail.surface,
      indicatorColor: p.rail.active,
      hoverColor: p.rail.hoverWash,
      hoverIconColor: p.rail.ink,
      selectedIconColor: p.rail.onActive,
      unselectedIconColor: p.rail.ink,
    );

/// The Gabel theme for `OiStepper`.
OiStepperThemeData gabelStepperTheme(GabelPalette p) => OiStepperThemeData(
  indicatorBorderColor: p.border,
  indicatorBorderWidth: 1,
  connectorColor: p.lineStrong,
  stepSpacing: 20,
  detailsSpacing: 2,
);

/// The Gabel theme for `OiSidebar`: 36 px items with 20 px icons, the
/// selected one lifted onto the sheet with a brand icon, and group labels in
/// the caption role.
OiSidebarThemeData gabelSidebarTheme(GabelPalette p, GabelText text) =>
    OiSidebarThemeData(
      contextBranchColor: p.lineStrong,
      headerHeight: 64,
      headerPadding: const EdgeInsets.fromLTRB(24, 16, 20, 16),
      headerTextStyle: text(16, 24, weight: 580),
      sectionHeaderStyle: text(
        12,
        16,
        weight: 500,
        tracking: .12,
        foreground: p.muted,
      ),
      sectionHeaderPadding: const EdgeInsets.fromLTRB(12, 20, 12, 6),
      labelGap: 12,
      itemSpacing: 2,
      plainBadges: true,
      badgeTextStyle: text.tabular(
        text(12, 16, weight: 500, foreground: p.muted),
      ),
      selectedIconColor: p.primaryInk,
      selectedBorderColor: const Color(0x00000000),
      selectedShadow: gabelShadowXs(p),
      width: 264,
      compactWidth: 64,
      itemHeight: 36,
      iconSize: 20,
      iconWidth: 20,
      itemPadding: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
      itemRadius: const BorderRadius.all(Radius.circular(8)),
      backgroundColor: p.canvas,
      foreground: p.ink,
      iconColor: p.muted,
      selectedBackground: p.sheet,
      selectedForeground: p.ink,
      textStyle: text.body,
      selectedTextStyle: text(14, 20, weight: 500),
    );

/// The Gabel theme for `OiDialog`: a 14 px sheet on the floating shadow.
OiDialogThemeData gabelDialogTheme(GabelPalette p) => OiDialogThemeData(
  borderRadius: const BorderRadius.all(Radius.circular(14)),
  contentPadding: const EdgeInsets.all(24),
  titleBodyGap: 8,
  contentButtonGap: 24,
  buttonGap: 8,
  backgroundColor: p.overlay,
  shadow: gabelFloatShadow(p),
);

/// The Gabel theme for `OiToast`: the inverse surface of the design's undo
/// toast.
OiToastThemeData gabelToastTheme(GabelPalette p) => OiToastThemeData(
  borderRadius: const BorderRadius.all(Radius.circular(10)),
  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  iconSize: 18,
  gap: 10,
  backgroundColor: p.inverse,
  shadow: gabelFloatShadow(p),
);

/// The Gabel theme for `OiTooltip`.
OiTooltipThemeData gabelTooltipTheme() => const OiTooltipThemeData(
  borderRadius: BorderRadius.all(Radius.circular(6)),
  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
);

/// The Gabel theme for `OiContextMenu`: menus on the overlay surface.
OiContextMenuThemeData gabelContextMenuTheme(GabelPalette p) =>
    OiContextMenuThemeData(
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      minWidth: 200,
      backgroundColor: p.overlay,
      borderColor: const Color(0x00000000),
      shadow: gabelFloatShadow(p),
    );
