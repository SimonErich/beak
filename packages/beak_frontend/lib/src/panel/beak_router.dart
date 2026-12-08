import 'dart:async';

import 'package:beak_core/beak_core.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:obers_ui/obers_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../auth/beak_auth_adapter.dart';
import '../auth/beak_auth_gate.dart';
import '../auth/beak_auth_page.dart';
import '../di/beak_locator.dart';
import '../form/beak_configured_form.dart';
import '../localization/beak_label_language.dart';
import '../localization/beak_localizations.dart';
import '../pages/beak_not_found_page.dart';
import '../pages/beak_resource_pages.dart';
import '../pages/beak_screen_view.dart';
import 'beak_auth_config.dart';
import 'beak_idle_lock.dart';
import 'beak_maintenance_config.dart';
import 'beak_navigation.dart';
import 'beak_panel_access.dart';
import 'beak_panel_config.dart';
import 'beak_resource_screen.dart';
import 'beak_routes.dart';
import 'beak_screen.dart';
import 'beak_shell.dart';

/// Builds the panel's router from [config]: a shell route wrapping every
/// resource's generated list/create/show/edit pages and every custom
/// [BeakScreen]; plus auth, error, and maintenance routes mounted outside the
/// shell. `/` is the screen that claims it, and otherwise redirects to the
/// panel's home destination ([BeakPanelConfig.home], then the first visible
/// navigation destination).
///
/// [BeakPanel] calls this after [registerBeakDependencies], so the pages
/// resolve their [BeakDataSource] from [beakLocator] on their first frame.
/// Resource routes are intentionally flat rather than nested: nesting would
/// keep a list page alive under its create/show/edit children, so returning
/// to the list would show stale rows instead of re-querying.
// --8<-- [start:createBeakRouter]
GoRouter createBeakRouter(
  BeakPanelConfig config, {
  BeakAuthRouterRefresh? authRefresh,
  BeakPanelAccess? access,
}) => GoRouter(
  refreshListenable: authRefresh,
  redirect: (_, state) =>
      _maintenanceRedirect(config.maintenance, state.uri.path) ??
      authRefresh?.redirect(state.uri.path),
  routes: [
    ...beakPanelRoutes(config, authRefresh: authRefresh, access: access),
    ...beakAuthRoutes(config, authRefresh: authRefresh),
    ..._maintenanceRoutes(config.maintenance),
    ..._errorRoutes(config),
  ],
  // An unmatched path keeps the panel's navigation around the page, so the
  // way back is where it always is.
  // A signed-out visitor gets a plain page leading back to sign-in.
  errorBuilder: (context, state) => _signedOut(context, config)
      ? OiErrorPage.notFound(
          title: BeakLocalizations.of(context).notFoundTitle,
          label: BeakLocalizations.of(context).notFoundTitle,
          description: BeakLocalizations.of(
            context,
          ).notFoundPath(state.uri.path),
          actionLabel: BeakLocalizations.of(context).authBackToLogin,
          onAction: () => context.go(BeakRoutes.login),
        )
      : _panelChrome(
          context,
          config,
          uri: state.uri,
          authRefresh: authRefresh,
          child: BeakNotFoundPage(config: config, path: state.uri.path),
        ),
);

// --8<-- [end:createBeakRouter]

/// Whether the panel signs people in and nobody is signed in right now.
bool _signedOut(BuildContext context, BeakPanelConfig config) =>
    config.auth != null &&
    config.auth?.resolveAdapter(context)?.state.value is! BeakAuthAuthenticated;

/// The shell, sign-in gate and idle lock around a routed page at [uri]; a
/// full-screen form gets the gate without the shell.
Widget _panelChrome(
  BuildContext context,
  BeakPanelConfig config, {
  required Uri uri,
  required BeakAuthRouterRefresh? authRefresh,
  required Widget child,
}) => BeakLabelLanguage(
  child: _watchAuth(context, config, (context) {
    final shell = _fullScreenRoute(config, uri.path)
        ? child
        : BeakShell(config: config, currentUri: uri, child: child);
    final auth = config.auth;
    if (auth == null) return shell;
    return BeakAuthGate(
      adapter:
          config.auth?.resolveAdapter(context) ??
          (throw const BeakConfigurationException(
            'The panel signs people in but has no session: pass an adapter '
            'to BeakAuthConfig or register the session store.',
          )),
      child: switch (auth.idleLockTimeout) {
        final Duration timeout => BeakIdleLock(
          timeout: timeout,
          authRefresh: authRefresh,
          child: shell,
        ),
        null => shell,
      },
    );
  }),
);

/// Routes and shell for embedding Beak in a host application's router.
///
/// The host registers Beak dependencies, owns the app widget and authentication,
/// and can put these routes inside its own guarded shell. No second router or
/// authentication routes are created.
///
/// Pass the [authRefresh] the router listens to, so the idle lock keeps the
/// panel closed until it is unlocked. Without it the lock only navigates to
/// `/lock`, and a later navigation, the browser's Back button for one, leaves it.
///
/// [access] is the account's [BeakPanelAccess] the route guards ask; it
/// defaults to the one [registerBeakDependencies] registered in [beakLocator].
List<RouteBase> beakPanelRoutes(
  BeakPanelConfig config, {
  BeakAuthRouterRefresh? authRefresh,
  BeakPanelAccess? access,
}) {
  BeakPanelAccess accessNow() => access ?? _registeredAccess();
  return [
    ShellRoute(
      builder: (context, state, child) => _panelChrome(
        context,
        config,
        uri: state.uri,
        authRefresh: authRefresh,
        child: child,
      ),
      routes: [
        // `/` is claimed by a screen, or forwards to the panel's home; sign-in
        // and the error pages' back actions rely on it landing somewhere real.
        if (!_hasHomePage(config))
          GoRoute(
            path: BeakRoutes.home,
            redirect: (_, _) =>
                _homeLocation(config, accessNow()) ?? BeakRoutes.forbidden,
          ),
        // Flat routes on purpose: nested routes would keep the list page
        // alive under create/show/edit, so returning to it would show
        // stale data instead of re-querying.
        for (final resource in config.resources) ...[
          GoRoute(
            path: resource.route,
            onExit: (context, state) => _confirmExit(context, config),
            redirect: (_, _) =>
                resource.isVisibleTo(accessNow()) ? null : BeakRoutes.forbidden,
            builder: (context, state) => _watchAuth(
              context,
              config,
              (context) =>
                  _customResourceScreen(
                    resource.screenFor(BeakScreenRole.list),
                    context,
                    null,
                  ) ??
                  BeakResourceListPage(
                    resource: resource,
                    dataSource: beakDependencies(context)<BeakDataSource>(),
                  ),
            ),
          ),
          GoRoute(
            path: BeakRoutes.createPattern(resource.route),
            onExit: (context, state) => _confirmExit(context, config),
            redirect: (_, _) => resource.allowsCreateTo(accessNow())
                ? null
                : BeakRoutes.forbidden,
            builder: (context, state) => _watchAuth(
              context,
              config,
              (context) =>
                  _customResourceScreen(
                    resource.screenFor(BeakScreenRole.create),
                    context,
                    null,
                  ) ??
                  BeakResourceCreatePage(
                    resource: resource,
                    dataSource: beakDependencies(context)<BeakDataSource>(),
                  ),
            ),
          ),
          GoRoute(
            path: BeakRoutes.editPattern(resource.route),
            onExit: (context, state) => _confirmExit(context, config),
            redirect: (_, _) => resource.allowsEditTo(accessNow())
                ? null
                : BeakRoutes.forbidden,
            builder: (context, state) => _watchAuth(
              context,
              config,
              (context) =>
                  _customResourceScreen(
                    resource.screenFor(BeakScreenRole.edit),
                    context,
                    state.pathParameters[BeakRoutes.idParameter],
                  ) ??
                  BeakResourceEditPage(
                    resource: resource,
                    dataSource: beakDependencies(context)<BeakDataSource>(),
                    recordId:
                        state.pathParameters[BeakRoutes.idParameter] ?? '',
                  ),
            ),
          ),
          GoRoute(
            path: BeakRoutes.showPattern(resource.route),
            onExit: (context, state) => _confirmExit(context, config),
            redirect: (_, _) =>
                resource.isVisibleTo(accessNow()) ? null : BeakRoutes.forbidden,
            builder: (context, state) => _watchAuth(
              context,
              config,
              (context) =>
                  _customResourceScreen(
                    resource.screenFor(BeakScreenRole.read),
                    context,
                    state.pathParameters[BeakRoutes.idParameter],
                  ) ??
                  BeakResourceShowPage(
                    resource: resource,
                    dataSource: beakDependencies(context)<BeakDataSource>(),
                    recordId:
                        state.pathParameters[BeakRoutes.idParameter] ?? '',
                  ),
            ),
          ),
        ],
        for (final screen in config.pages)
          GoRoute(
            path: screen.path,
            redirect: (_, _) => screen.isAccessibleTo(accessNow())
                ? null
                : BeakRoutes.forbidden,
            builder: (context, state) => _watchAuth(
              context,
              config,
              (context) => BeakScreenView(screen: screen),
            ),
          ),
      ],
    ),
  ];
}

Widget? _customResourceScreen(
  BeakResourceScreen? screen,
  BuildContext context,
  Object? id,
) => switch (screen) {
  final BeakCustomResourceScreen custom => custom.builder(context, id),
  _ => null,
};

// GoRouter refresh reevaluates redirects but can retain the same route child.
// Preserve controllers during a same-identity permission refresh, but reset
// routed state when the principal changes. A shell key alone is insufficient:
// the nested Navigator owns a global key and can otherwise reparent old pages.
Widget _watchAuth(
  BuildContext context,
  BeakPanelConfig config,
  WidgetBuilder builder,
) {
  if (config.auth == null) return Builder(builder: builder);
  final access = BeakPanelAccess.of(context);
  return SignalBuilder(
    builder: (context) {
      final principal = access.principal;
      return KeyedSubtree(key: ValueKey(principal), child: builder(context));
    },
  );
}

/// The access [registerBeakDependencies] registered in [beakLocator], for a
/// router built without an explicit one; anonymous when none is registered.
BeakPanelAccess _registeredAccess() =>
    beakLocator.maybeGet<BeakPanelAccess>() ?? BeakPanelAccess.anonymous;

/// Whether a custom page claims the home route `/`.
bool _hasHomePage(BeakPanelConfig config) =>
    config.pages.any((screen) => screen.path == BeakRoutes.home);

/// Where `/` forwards when no page claims it: [BeakPanelConfig.home] while it
/// is visible, and otherwise the first visible navigation destination in the
/// order the shell lists them. `null` when the panel has nothing to show.
String? _homeLocation(BeakPanelConfig config, BeakPanelAccess access) {
  final resources = {
    for (final resource in config.resources) resource.model.table: resource,
  };
  bool visible(BeakNavigationItem item) => item.isVisibleTo(access, resources);
  final home = config.home;
  if (home != null) {
    final reachable = switch (home) {
      final BeakResource resource => resource.isVisibleTo(access),
      final BeakScreen screen => screen.isAccessibleTo(access),
      _ => true,
    };
    if (reachable) return home.location;
  }
  final sections = config.navigation?.sections ?? const [];
  for (final section in [
    ...sections.where((section) => !section.bottom),
    ...sections.where((section) => section.bottom),
  ]) {
    for (final item in section.items) {
      if (visible(item)) return item.route;
    }
  }
  for (final resource in config.navigationResources) {
    if (resource.isVisibleTo(access)) return resource.route;
  }
  for (final screen in config.pages) {
    if (screen.showInNav && screen.isAccessibleTo(access)) return screen.path;
  }
  return null;
}

/// Authentication routes for standalone or host-router composition.
///
/// Mount outside a loading gate so sign-in permission resolution cannot unmount
/// the form awaiting its outcome. Registration/recovery require explicit opt-in
/// and a backend capability; direct URLs cannot enable an absent workflow.
///
/// [authRefresh] is the one given to [beakPanelRoutes]: a successful unlock
/// releases the idle lock on it.
// --8<-- [start:beakAuthRoutes]
List<RouteBase> beakAuthRoutes(
  BeakPanelConfig config, {
  BeakAuthRouterRefresh? authRefresh,
}) {
  final auth = config.auth ?? const BeakAuthConfig();
  GoRoute route(String path, BeakAuthMode mode) => GoRoute(
    path: path,
    builder: (context, state) => BeakAuthPage(
      key: ValueKey(mode),
      title: config.title,
      config: auth,
      mode: mode,
      onSignedIn: () => context.go(
        mode == BeakAuthMode.login ? BeakRoutes.home : BeakRoutes.login,
      ),
      onModeChanged: (next) => context.go(switch (next) {
        BeakAuthMode.login => BeakRoutes.login,
        BeakAuthMode.register => BeakRoutes.register,
        BeakAuthMode.recover => BeakRoutes.recover,
      }),
    ),
  );
  return [
    route(BeakRoutes.login, BeakAuthMode.login),
    if (auth.allowsRegistration)
      route(BeakRoutes.register, BeakAuthMode.register),
    if (auth.allowsRecovery) route(BeakRoutes.recover, BeakAuthMode.recover),
    GoRoute(
      path: BeakRoutes.lock,
      builder: (context, state) => OiAuthPage.lock(
        label: config.title,
        userName: auth.lockUserName ?? config.title,
        onUnlock: (password) async {
          final unlocked =
              await (auth.onUnlock?.call(password) ??
                  Future<bool>.value(false));
          if (unlocked) authRefresh?.unlock();
          if (unlocked && context.mounted) context.go(BeakRoutes.home);
          return unlocked;
        },
      ),
    ),
  ];
}
// --8<-- [end:beakAuthRoutes]

/// The page [maintenance] sends [path] to, or `null` when [path] may stay.
String? _maintenanceRedirect(BeakMaintenanceConfig? maintenance, String path) {
  final target = switch (maintenance?.redirectTo) {
    BeakMaintenancePage.maintenance => BeakRoutes.maintenance,
    BeakMaintenancePage.comingSoon => BeakRoutes.comingSoon,
    null => null,
  };
  if (target == null ||
      const {BeakRoutes.maintenance, BeakRoutes.comingSoon}.contains(path)) {
    return null;
  }
  return target;
}

// --8<-- [start:maintenanceRoutes]
List<RouteBase> _maintenanceRoutes(BeakMaintenanceConfig? maintenance) {
  if (maintenance == null) {
    return const [];
  }
  return [
    GoRoute(
      path: BeakRoutes.maintenance,
      builder: (context, state) => OiMaintenancePage(
        label: maintenance.maintenanceTitle,
        title: maintenance.maintenanceTitle,
        description: maintenance.maintenanceDescription,
        estimatedReturn: maintenance.estimatedReturn,
        showCountdown: maintenance.estimatedReturn != null,
      ),
    ),
    GoRoute(
      path: BeakRoutes.comingSoon,
      builder: (context, state) => OiMaintenancePage(
        label: maintenance.comingSoonTitle,
        title: maintenance.comingSoonTitle,
        description: maintenance.comingSoonDescription,
        estimatedReturn: maintenance.launchAt,
        showCountdown: maintenance.launchAt != null,
      ),
    ),
  ];
}
// --8<-- [end:maintenanceRoutes]

List<RouteBase> _errorRoutes(BeakPanelConfig config) => [
  GoRoute(
    path: BeakRoutes.forbidden,
    builder: (context, state) => _forbiddenPage(context, config),
  ),
  GoRoute(
    path: BeakRoutes.serverError,
    builder: (context, state) => OiErrorPage.serverError(
      actionLabel: BeakLocalizations.of(context).backToDashboard,
      onAction: () => context.go(BeakRoutes.home),
    ),
  ),
];

/// The access-denied page. An account the panel refuses altogether cannot use
/// "back to the dashboard", which leads straight back here, so it is offered
/// the sign-in page instead, after its session ends.
Widget _forbiddenPage(BuildContext context, BeakPanelConfig config) {
  final strings = BeakLocalizations.of(context);
  final adapter = config.auth?.resolveAdapter(context);
  return SignalBuilder(
    builder: (context) {
      final refused = switch (adapter?.state.value) {
        BeakAuthAuthenticated(:final identity) => !identity.canAccessPanel,
        _ => false,
      };
      return OiErrorPage.forbidden(
        actionLabel: refused
            ? strings.authBackToLogin
            : strings.backToDashboard,
        onAction: switch (adapter) {
          final BeakAuthAdapter session when refused => () => unawaited(
            session.logout(),
          ),
          _ => () => context.go(BeakRoutes.home),
        },
      );
    },
  );
}

/// Asks about leaving a form with unsaved changes, except while the idle lock
/// is closing the panel or after the session has ended: the dialog would keep
/// the lock screen or the sign-in page waiting for someone who cannot save
/// anyway, and "Stay" would leave a signed-out visitor on a protected page.
Future<bool> _confirmExit(BuildContext context, BeakPanelConfig config) async =>
    isBeakPanelLocking(context) ||
    _sessionEnded(context, config) ||
    await beakConfirmFormExit(context);

/// Whether the panel has an authentication adapter whose session is over.
bool _sessionEnded(BuildContext context, BeakPanelConfig config) =>
    config.auth?.resolveAdapter(context)?.state.value is BeakAuthGuest;

bool _fullScreenRoute(BeakPanelConfig config, String path) {
  for (final resource in config.resources) {
    if (!path.startsWith('${resource.route}/')) continue;
    final role = path == BeakRoutes.createPattern(resource.route)
        ? BeakScreenRole.create
        : path.endsWith('/edit')
        ? BeakScreenRole.edit
        : BeakScreenRole.read;
    final screen = resource.screenFor(role);
    return screen is BeakFormScreen && screen.fullScreen;
  }
  return false;
}
