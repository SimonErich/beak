import 'dart:async';

import 'package:beak_core/beak_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:obers_ui/obers_ui.dart';

import '../actions/beak_model_action_runner.dart';
import '../actions/beak_pending_actions.dart';
import '../attention/beak_attention_bell.dart';
import '../attention/beak_attention_source.dart';
import '../auth/beak_account_menu.dart';
import '../auth/beak_auth_adapter.dart';
import '../auth/beak_logout_button.dart';
import '../data/beak_data_changes.dart';
import '../di/beak_locator.dart';
import '../formatting/beak_formatting.dart';
import '../localization/beak_localizations.dart';
import '../state/use_beak_signal.dart';
import 'beak_back_button.dart';
import 'beak_command_bar.dart';
import 'beak_help.dart';
import 'beak_navigation.dart';
import 'beak_notifications.dart';
import 'beak_panel_access.dart';
import 'beak_panel_config.dart';
import 'beak_routes.dart';
import 'beak_shell_page_scope.dart';
import 'beak_shell_view_model.dart';
import 'beak_theme_controller.dart';

/// The panel chrome around every routed page: an `OiAppShell` whose
/// navigation is generated from the configured resources and pages, grouped
/// by their optional sections, with a live theme toggle in the top bar.
final class BeakShell extends HookWidget {
  /// Wraps [child], the page shown at [currentUri], in the panel chrome of
  /// [config].
  const BeakShell({
    required this.config,
    required this.currentUri,
    required this.child,
    super.key,
  });

  /// The panel the chrome is generated from.
  final BeakPanelConfig config;

  /// The location being shown. Passed in rather than read from the router
  /// state, which an unmatched location's error page does not have.
  final Uri currentUri;

  /// The routed page.
  final Widget child;

  /// The path of [currentUri].
  String get currentPath => currentUri.path;

  @override
  Widget build(BuildContext context) {
    final access = BeakPanelAccess.of(context);
    final resources = {
      for (final resource in config.resources) resource.model.table: resource,
    };
    bool visible(BeakNavigationItem item) =>
        item.isVisibleTo(access, resources);
    final sections =
        config.navigation?.sections
            .where((section) => section.items.any(visible))
            .toList() ??
        [];
    final section =
        sections
            .where(
              (section) => section.items.any((item) {
                final path = Uri.parse(item.route).path;
                return currentPath == path || currentPath.startsWith('$path/');
              }),
            )
            .firstOrNull ??
        sections.firstOrNull;
    final recordResource = config.resources
        .where(
          (resource) =>
              currentPath.startsWith('${resource.route}/') &&
              !currentPath.endsWith('/create'),
        )
        .firstOrNull;
    final recordId = recordResource == null
        ? null
        : Uri.decodeComponent(
            currentPath
                .substring(recordResource.route.length + 1)
                .split('/')
                .first,
          );
    // The page publishes the record it loaded; a model named through its
    // translations is not fetched a second time by the shell.
    final pageRecord = useMemoized(
      () => ValueNotifier<Map<String, BeakRecord>>(const {}),
    );
    useEffect(() => pageRecord.dispose, [pageRecord]);
    useEffect(() {
      pageRecord.value = const {};
      return null;
    }, [recordId]);
    final published = useValueListenable(pageRecord);
    final source = beakDependencies(context)<BeakDataSource>();
    final viewModel = useMemoized(() => BeakShellViewModel(source), [source]);
    useEffect(() => viewModel.dispose, [viewModel]);
    final revision = useBeakDataRevision(
      source,
      table: recordResource?.model.table ?? '',
    );
    useEffect(() {
      final fetched =
          config.navigation == null ||
              recordResource?.model.translationDisplay != null
          ? null
          : recordResource;
      unawaited(viewModel.loadRecord(fetched, recordId));
      return null;
    }, [viewModel, recordResource, recordId, revision]);
    final fetchedRecord = useBeakSignal(viewModel.record);
    final currentRecord =
        switch ((recordResource, recordId)) {
          (final BeakResource resource, final String id) =>
            published[BeakShellPageScope.recordKey(resource.model.table, id)],
          _ => null,
        } ??
        fetchedRecord;
    final countRevision = useBeakDataRevision(source);
    useEffect(() {
      unawaited(
        viewModel.loadCounts([
          for (final item in section?.items ?? const <BeakNavigationItem>[])
            if (item.showCount && visible(item))
              (item: item, resource: resources[item.model!.table]!),
        ]),
      );
      return null;
    }, [viewModel, section, config.resources, countRevision]);
    final navigationCounts = useBeakSignal(viewModel.counts);
    final recordLabel = switch ((currentRecord, recordResource)) {
      (final BeakRecord record, final BeakResource resource) =>
        _recordLabel(context, resource.model, record) ?? recordId ?? '',
      _ => recordId ?? '',
    };
    final recordMonospace =
        section?.items.any(
          (item) =>
              item.model?.table == recordResource?.model.table &&
              item.recordLabelMonospace,
        ) ??
        false;
    // The top bar names the page, the sidebar header its workspace.
    final currentItem = section?.items
        .where((item) => visible(item) && item.matches(currentUri))
        .firstOrNull;
    final pageTitle = currentItem?.titleWith(
      resources[currentItem.model?.table],
    );
    OiNavItem navItem(BeakNavigationItem item) {
      final resource = resources[item.model?.table];
      return OiNavItem(
        label: item.titleWith(resource),
        icon: item.iconWith(resource) ?? OiIcons.layoutDashboard,
        section: item.group,
        route: item.route,
        badge: item.showCount
            ? navigationCounts[item.route]?.toString() ?? '—'
            : null,
        children:
            currentRecord != null &&
                recordResource == resource &&
                item.preset == null &&
                (config.navigation?.showCurrentRecord ?? false)
            ? [
                OiNavItem(
                  label: recordLabel,
                  contextChild: config.navigation?.currentRecordBranch ?? false,
                  monospace: item.recordLabelMonospace,
                  icon: resource!.icon.icon,
                  route: BeakRoutes.show(resource.model.table, recordId!),
                ),
              ]
            : null,
      );
    }

    final themeController = beakDependencies(context)<BeakThemeController>();
    final showThemeToggle = config.navigation?.showThemeToggle ?? true;
    final authAdapter = config.auth?.resolveAdapter(context);
    // A signed-in panel gets an account menu in the top bar's last slot,
    // holding the theme choice and sign-out, unless the navigation brings
    // its own.
    final Widget? accountMenu =
        config.navigation?.userMenu ??
        (authAdapter == null
            ? null
            : BeakAccountMenu(
                adapter: authAdapter,
                themeController: showThemeToggle ? themeController : null,
              ));
    final themeInAccountMenu =
        config.navigation?.userMenu == null && authAdapter != null;
    final workspaceCreate = config.navigation?.showCreateAction == true
        ? section?.items
              .where((item) => item.model != null && visible(item))
              .map((item) => resources[item.model!.table])
              .whereType<BeakResource>()
              .where((resource) => resource.allowsCreateTo(access))
              .firstOrNull
        : null;
    void openCommandBar() => openBeakCommandBar(context, config);
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = MediaQuery.of(context);
        // The panel may occupy a split view narrower than the window. Resolve
        // shell navigation and all descendant breakpoints against its own space.
        final size = Size(
          constraints.hasBoundedWidth
              ? constraints.maxWidth
              : viewport.size.width,
          constraints.hasBoundedHeight
              ? constraints.maxHeight
              : viewport.size.height,
        );
        return MediaQuery(
          data: viewport.copyWith(size: size),
          child: Builder(
            builder: (context) {
              final ownsBreadcrumbs =
                  config.navigation != null &&
                  recordResource != null &&
                  MediaQuery.sizeOf(context).width >= 600;
              return CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.keyK, control: true):
                      openCommandBar,
                  const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
                      openCommandBar,
                },
                child: Focus(
                  autofocus: true,
                  child: OiAppShell(
                    label: config.title,
                    title:
                        MediaQuery.sizeOf(context).width < 600 ||
                            ownsBreadcrumbs
                        ? null
                        : config.navigation == null
                        ? config.title
                        : recordResource?.effectiveNavigationTitle ??
                              pageTitle ??
                              section?.label ??
                              config.title,
                    breadcrumbs: ownsBreadcrumbs
                        ? [
                            OiBreadcrumbItem(
                              label: recordResource.effectiveNavigationTitle,
                              onTap: () => context.go(
                                BeakBackButton.destination(
                                  currentUri,
                                  recordResource.route,
                                ),
                              ),
                            ),
                            OiBreadcrumbItem(
                              label: recordLabel,
                              monospace: recordMonospace,
                            ),
                          ]
                        : null,
                    search: config.navigation?.searchInHeader == true
                        ? SizedBox(
                            width: MediaQuery.sizeOf(context).width < 900
                                ? 180
                                : 360,
                            child: OiSearchTrigger(
                              label: beakSearchLabel(context, config),
                              shortcut: beakSearchShortcut(config),
                              onPressed: openCommandBar,
                            ),
                          )
                        : null,
                    onSearch: config.navigation?.searchInHeader == true
                        ? openCommandBar
                        : null,
                    searchLabel: beakSearchLabel(context, config),
                    sidebarCollapsible: config.sidebarCollapsible,
                    expandSidebarLabel: BeakLocalizations.of(
                      context,
                    ).expandSidebar,
                    collapseSidebarLabel: BeakLocalizations.of(
                      context,
                    ).collapseSidebar,
                    primaryNavigationLabel: BeakLocalizations.of(
                      context,
                    ).primaryNavigation(config.title),
                    sidebarDefaultCollapsed: config.sidebarDefaultCollapsed,
                    primaryNavigation: [
                      for (final section in sections.where(
                        (section) => !section.bottom,
                      ))
                        OiNavItem(
                          label: section.label,
                          icon: section.icon,
                          route: section.items.firstWhere(visible).route,
                        ),
                    ],
                    currentPrimaryRoute: section?.items
                        .firstWhere(visible)
                        .route,
                    onPrimaryNavigate: (route) => context.go(route),
                    primaryLeading: config.navigation?.leading,
                    primaryTrailing: sections.any((section) => section.bottom)
                        ? _BottomNavigation(
                            sections: sections
                                .where((section) => section.bottom)
                                .toList(),
                            current: section,
                            visible: visible,
                          )
                        : null,
                    navigationHeader: section == null
                        ? null
                        : config.navigation?.headerBuilder?.call(
                                context,
                                section.label,
                              ) ??
                              OiSidebarHeader(
                                title: section.label,
                                trailing: workspaceCreate == null
                                    ? null
                                    : OiButton.icon(
                                        icon: OiIcons.plus,
                                        label: BeakLocalizations.of(
                                          context,
                                        ).createIn(section.label),
                                        size: OiButtonSize.small,
                                        onTap: () => context.go(
                                          BeakRoutes.create(
                                            workspaceCreate.model.table,
                                          ),
                                        ),
                                      ),
                              ),
                    userMenu: accountMenu,
                    navigationFooter: config.navigation?.footer,
                    currentRoute:
                        currentRecord != null && recordResource != null
                        ? BeakRoutes.show(recordResource.model.table, recordId!)
                        : section?.items
                                  .where(
                                    (item) =>
                                        item.preset != null &&
                                        item.matches(currentUri),
                                  )
                                  .firstOrNull
                                  ?.route ??
                              section?.items
                                  .where((item) => item.matches(currentUri))
                                  .firstOrNull
                                  ?.route ??
                              currentPath,
                    onNavigate: (route) => context.go(route),
                    actions: [
                      ...?config.shellActions?.call(context),
                      // A panel with its own user menu and no actions of its
                      // own still gets a way to sign out.
                      if (config.shellActions == null &&
                          config.navigation?.userMenu != null &&
                          authAdapter != null)
                        BeakLogoutButton(adapter: authAdapter),
                      if (config.navigation?.help case final BeakHelp help)
                        BeakHelpButton(
                          help: help,
                          searchShortcut: beakSearchShortcut(config),
                        ),
                      if (config.navigation?.attention
                          case final List<BeakAttentionSource> attention
                          when attention.isNotEmpty)
                        BeakAttentionBell(sources: attention),
                      if (config.navigation?.searchInHeader != true)
                        OiButton.icon(
                          icon: OiIcons.search,
                          label: beakSearchHint(context, config),
                          onTap: openCommandBar,
                        ),
                      if (config.notifications
                          case final BeakNotificationSource source)
                        BeakNotificationBell(source: source),
                      // Listens directly to the controller: go_router preserves the
                      // shell across navigations, so it would not otherwise see mode
                      // changes.
                      if (showThemeToggle && !themeInAccountMenu)
                        ValueListenableBuilder<OiThemeMode>(
                          valueListenable: themeController,
                          builder: (context, mode, _) => OiThemeToggle(
                            currentMode: mode,
                            onModeChange: (next) =>
                                themeController.value = next,
                          ),
                        ),
                    ],
                    navigation: section != null
                        ? [
                            for (final item in section.items.where(visible))
                              navItem(item),
                          ]
                        : [
                            for (final resource in config.navigationResources)
                              if (resource.isVisibleTo(access))
                                OiNavItem(
                                  label: resource.effectiveNavigationTitle,
                                  icon: resource.icon.icon,
                                  route: resource.route,
                                  section: resource.navigationGroup,
                                ),
                            for (final screen in config.pages)
                              if (screen.showInNav &&
                                  screen.isAccessibleTo(access))
                                OiNavItem(
                                  label: screen.effectiveNavigationTitle,
                                  icon: screen.icon.icon,
                                  route: screen.path,
                                  section: screen.navigationGroup,
                                ),
                          ],
                    child: BeakPendingActions(
                      runner: beakDependencies(
                        context,
                      )<BeakModelActionRunner>(),
                      principal: switch (authAdapter?.state.value) {
                        BeakAuthAuthenticated(:final identity) => identity.id,
                        _ => null,
                      },
                      child: BeakShellPageScope(
                        ownsBreadcrumbs: ownsBreadcrumbs,
                        pageRecord: pageRecord,
                        child: child,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// The shell's name for [record]: its translated name or display column,
/// with a date shown in the panel's format. Null when it has none, so the
/// caller can fall back to the id.
String? _recordLabel(BuildContext context, BeakModel model, BeakRecord record) {
  final formatting = BeakFormatting.of(context);
  final label = switch (model.translationDisplay?.labelOf(record)) {
    final String text when text.isNotEmpty => text,
    _ => switch (record[model.displayColumnKey]?.raw) {
      final DateTime value => formatting.dateTime(value),
      null => null,
      final Object value => value.toString(),
    },
  };
  return label == null || label.trim().isEmpty ? null : label;
}

class _BottomNavigation extends StatelessWidget {
  const _BottomNavigation({
    required this.sections,
    required this.current,
    required this.visible,
  });
  final List<BeakNavigationSection> sections;
  final BeakNavigationSection? current;
  final bool Function(BeakNavigationItem) visible;
  @override
  Widget build(BuildContext context) => SizedBox(
    height:
        sections.length *
            ((context.components.navigationRail?.itemHeight ?? 32) +
                (context.components.navigationRail?.itemSpacing ?? 4)) +
        8,
    child: OiNavigationRail(
      items: [
        for (final section in sections)
          OiNavigationItem(
            icon: section.icon,
            label: section.label,
            tooltip: section.label,
          ),
      ],
      currentIndex: sections.indexWhere(
        (section) => section.key == current?.key,
      ),
      onTap: (index) =>
          context.go(sections[index].items.firstWhere(visible).route),
      width: context.components.appShell?.primaryNavigationWidth ?? 64,
      labelBehavior: OiRailLabelBehavior.none,
      semanticLabel: BeakLocalizations.of(context).workspaceSettings,
    ),
  );
}
