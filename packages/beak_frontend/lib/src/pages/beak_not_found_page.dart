import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:obers_ui/obers_ui.dart';

import '../formatting/beak_formatting.dart';
import '../localization/beak_localizations.dart';
import '../panel/beak_command_bar.dart';
import '../panel/beak_panel_access.dart';
import '../panel/beak_panel_config.dart';

/// The page for an unmatched route, shown inside the panel's shell so the
/// navigation stays where it was.
///
/// It names the problem, offers the command bar's search, a way home, the
/// first few destinations the account can open, and a reference with the
/// path and time that support can match a report against.
final class BeakNotFoundPage extends HookWidget {
  /// Creates the not-found page for [path] in the panel configured by
  /// [config].
  const BeakNotFoundPage({required this.config, required this.path, super.key});

  /// The panel whose navigation suggests destinations.
  final BeakPanelConfig config;

  /// The path that matched no route.
  final String path;

  /// How many destinations the page suggests.
  static const suggestionCount = 4;

  @override
  Widget build(BuildContext context) {
    final strings = BeakLocalizations.of(context);
    final colors = context.colors;
    // The moment the page opened, kept across rebuilds so the copied
    // reference is the one on screen.
    final openedAt = useMemoized(DateTime.now, [path]);
    final reference = strings.notFoundReference(
      path,
      BeakFormatting.of(context).dateTime(openedAt),
    );
    final suggestions = _suggestions(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: OiCard(
            padding: const EdgeInsets.all(40),
            child: OiColumn(
              breakpoint: context.breakpoint,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              gap: const OiResponsive<double>(0),
              children: [
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.surfaceSubtle,
                      borderRadius: context.radius.lg,
                      border: Border.all(color: colors.borderSubtle),
                    ),
                    child: OiIcon.decorative(
                      icon: OiIcons.compass,
                      size: 24,
                      color: colors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                OiLabel.code(
                  '404',
                  textAlign: TextAlign.center,
                  color: colors.textSubtle,
                ),
                const SizedBox(height: 4),
                OiLabel.h1(strings.notFoundTitle, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                OiLabel.body(
                  strings.notFoundDescription,
                  textAlign: TextAlign.center,
                  color: colors.textMuted,
                ),
                const SizedBox(height: 28),
                OiSearchTrigger(
                  label: beakSearchLabel(context, config),
                  shortcut: beakSearchShortcut(config),
                  onPressed: () => openBeakCommandBar(context, config),
                ),
                const SizedBox(height: 16),
                Center(
                  child: OiButton.primary(
                    label: strings.backToDashboard,
                    icon: OiIcons.layoutDashboard,
                    onTap: () => context.go('/'),
                  ),
                ),
                if (suggestions.isNotEmpty) ...[
                  const SizedBox(height: 32),
                  Container(height: 1, color: colors.borderSubtle),
                  const SizedBox(height: 24),
                  OiLabel.h4(strings.notFoundSuggestions),
                  const SizedBox(height: 12),
                  _SuggestionGrid(suggestions: suggestions),
                ],
                const SizedBox(height: 24),
                Container(height: 1, color: colors.borderSubtle),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OiLabel.caption(
                        reference,
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 16),
                    OiButton.ghost(
                      label: strings.copyReference,
                      icon: OiIcons.copy,
                      size: OiButtonSize.small,
                      onTap: () => _copy(context, reference),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The first destinations of the navigation the account can open, the
  /// home screen excluded.
  List<_Suggestion> _suggestions(BuildContext context) {
    final access = BeakPanelAccess.of(context);
    final resources = {
      for (final resource in config.resources) resource.model.table: resource,
    };
    final sections = config.navigation?.sections;
    final items = sections == null
        ? [
            for (final resource in config.navigationResources)
              if (resource.isVisibleTo(access))
                _Suggestion(
                  label: resource.effectiveNavigationTitle,
                  icon: resource.icon.icon,
                  route: resource.route,
                ),
          ]
        : [
            for (final section in sections.where((section) => !section.bottom))
              for (final item in section.items)
                if (item.route != '/' &&
                    (item.screen?.isAccessibleTo(access) ?? true) &&
                    (item.model == null ||
                        (resources[item.model!.table]?.isVisibleTo(access) ??
                            false)))
                  _Suggestion(
                    label: item.titleWith(resources[item.model?.table]),
                    icon:
                        item.iconWith(resources[item.model?.table]) ??
                        section.icon,
                    route: item.route,
                  ),
          ];
    return items.take(suggestionCount).toList();
  }

  Future<void> _copy(BuildContext context, String reference) async {
    final copied = BeakLocalizations.of(context).referenceCopied;
    await Clipboard.setData(ClipboardData(text: reference));
    if (context.mounted) {
      OiToast.show(context, message: copied, level: OiToastLevel.success);
    }
  }
}

final class _Suggestion {
  const _Suggestion({
    required this.label,
    required this.icon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final String route;
}

/// The suggested destinations as two columns of tiles, one on a phone.
final class _SuggestionGrid extends StatelessWidget {
  const _SuggestionGrid({required this.suggestions});

  final List<_Suggestion> suggestions;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth < 420 ? 1 : 2;
      final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final suggestion in suggestions)
            SizedBox(width: width, child: _SuggestionTile(suggestion)),
        ],
      );
    },
  );
}

final class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile(this.suggestion);

  final _Suggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return OiTappable(
      semanticLabel: suggestion.label,
      onTap: () => context.go(suggestion.route),
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: colors.surfaceSubtle,
          borderRadius: context.radius.lg,
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: context.radius.md,
              ),
              child: OiIcon.decorative(
                icon: suggestion.icon,
                size: 16,
                color: colors.textMuted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OiLabel.body(
                suggestion.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            OiIcon.decorative(
              icon: OiIcons.chevronRight,
              size: 16,
              color: colors.textSubtle,
            ),
          ],
        ),
      ),
    );
  }
}
