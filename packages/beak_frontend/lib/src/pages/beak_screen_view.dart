import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:obers_ui/obers_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../blocks/beak_block.dart';
import '../blocks/beak_block_host.dart';
import '../common/use_beak_hour.dart';
import '../localization/beak_localizations.dart';
import '../panel/beak_panel_access.dart';
import '../panel/beak_screen.dart';

/// Renders a [BeakScreen]: its declarative [BeakBlock] body, optionally
/// inside the standard page chrome.
///
/// A framed screen supplies a page header and gutters without painting a
/// surface behind its body. Blocks own their individual surfaces; an unframed
/// screen renders the body full-bleed for calendars,
/// kanban boards, and other screens that own their whole viewport.
///
/// The screen follows the clock: its [BeakScreen.heading] is built again each
/// hour, and when the calendar day changes the body is rebuilt from scratch,
/// so its blocks fetch again with dates relative to the new day.
class BeakScreenView extends HookWidget {
  /// Creates the view for [screen]; [clock] is the time source, replaced by
  /// tests.
  const BeakScreenView({
    required this.screen,
    this.clock = DateTime.now,
    super.key,
  });

  /// The screen to render.
  final BeakScreen screen;

  /// Where the screen reads the time from.
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) {
    final now = useBeakHour(clock);
    return SignalBuilder(
      builder: (context) {
        if (!screen.isAccessibleTo(BeakPanelAccess.of(context))) {
          return OiErrorPage.forbidden();
        }
        final body = KeyedSubtree(
          key: ValueKey(DateTime(now.year, now.month, now.day)),
          child: BeakBlockHost(block: screen.body),
        );
        if (!screen.framed) {
          return body;
        }
        final heading = screen.heading?.call(context);
        final gutter = MediaQuery.sizeOf(context).width < 700 ? 16.0 : 32.0;
        return OiPageLayout(
          asideLabel: BeakLocalizations.of(context).summary,
          padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 40),
          gap: 24,
          header: OiPageHeader(
            title: heading?.title ?? screen.title,
            subtitle: heading?.subtitle,
            titleVariant: OiLabelVariant.h1,
            padding: EdgeInsets.zero,
          ),
          scrollable: true,
          child: body,
        );
      },
    );
  }
}
