---
title: Auth and idle-lock
description: Put a sign-in in front of the panel, choose who owns the session, and lock the shell after inactivity. Routes, redirects and the limits of each.
type: guide
audience: [beginner, expert]
status: stable
---

# Auth and idle-lock

A new panel has no sign-in. A `/login` route exists, and nothing sends anyone to it. After this page you can put the panel behind a session, decide whether Beak's HTTP store or your own adapter owns that session, and lock the shell after a stretch of inactivity.

Auth has two halves, and this page is the panel's. The server decides who may sign in and what each account may do. The panel signs in, keeps the session and sends it with every request. Hiding a button is not protection: a client that skips the panel skips the check too, so the rules live in the server's [policies](../backend/auth-and-policies.md).

## At a glance

| | |
| --- | --- |
| Switched on by | `auth:` on `BeakPanel` or `BeakPanelConfig`. Generated panel: `lib/auth.dart`, written by `beak eject auth` |
| Left out | No gate and no redirect. A `/login` route is still mounted, and nothing sends anyone to it |
| Default session | `BeakSessionStore`: `POST /api/auth/login`, then a bearer token held in memory |
| Your own backend | `BeakAuthConfig(adapter: ...)` with a `BeakAuthAdapter` |
| Routes | `/login`, `/register` and `/recover` (both opt in), `/lock`. All outside the shell |
| Idle lock | `idleLockTimeout` and `onUnlock`, both on `BeakAuthConfig` |
| Enforces access | No. The server does |

## Switch it on

Start with the server, because a panel with `auth:` in front of a server without accounts is a login form nobody can pass. `BeakAuthSessions` holds the store sessions live in, the accounts that may sign in and the secret that hashes their passwords:

```dart title="packages/beak_backend/lib/src/auth/auth_router.dart"
--8<-- "packages/beak_backend/lib/src/auth/auth_router.dart:BeakAuthSessions"
```

Hand it to `BeakServer(authSessions: ...)`. In a generated project that is `defaults.build(authSessions: ...)` in `lib/server.dart`, see [Running the server](../backend/running-the-server.md). The server then mounts `POST /api/auth/login`, `POST /api/auth/logout` and `GET /api/auth/me`, and turns the bearer token on every other request into a principal. That only names the caller. What the caller may do is the server's policy, and `BeakServer` allows everything until you give it one: [Auth and policies](../backend/auth-and-policies.md).

Now the panel. The generated panel and the authored panel both take the same `BeakAuthConfig`:

=== "Generated panel"

    ```console
    $ beak eject auth
      created lib/auth.dart

      run `beak prepare` to wire it up
    ```

    The file returns Beak's default, so it compiles and changes nothing until your first edit:

    ```dart title="lib/auth.dart"
    import 'package:beak/panel.dart';

    /// Which auth routes the panel mounts, and what they call.
    ///
    /// The default adapter uses the server's generated `/api/auth/login`.
    /// Supply a BeakAuthAdapter for another backend. Registration and password
    /// recovery stay disabled unless both configured and supported by the adapter.
    BeakAuthConfig beakAuth() => const BeakAuthConfig();
    ```

    `beak prepare` finds `beakAuth()` and writes `auth: auth.beakAuth()` into `lib/beak/panel.g.dart`. Only the function name matters, the file may hold more.

=== "Authored panel"

    `BeakPanel` takes `auth:` directly. Illustrative, with the real constructor:

    ```dart
    BeakPanel(
      title: 'Shop',
      resources: [ProductResource()],
      auth: const BeakAuthConfig(),
    )
    ```

That is all the panel needs. The default store does the rest:

!!! note "What just happened"
    - The store starts as a guest, so the router sends the first request to `/login`.
    - The form posts `username` and `password` to `/api/auth/login`. The server answers with a `token` and the `principal` (`id`, `roles`).
    - `BeakSessionStore` keeps that `BeakSession` in memory, and the client adds `Authorization: Bearer <token>` to every request from then on.
    - The state change reaches the router, and the redirect below moves the visitor to `/`.

!!! question "What this skipped"
    - Who may read or write which table is the server's [policy](../backend/auth-and-policies.md), not the panel's.
    - Your own user system, or Serverpod, replaces the store with an adapter, see [Bring your own backend](#bring-your-own-backend).

## What a visitor sees

`BeakAuthRouterRefresh` watches the adapter's state and decides every navigation. The whole rule set:

```dart title="packages/beak_frontend/lib/src/auth/beak_auth_gate.dart"
--8<-- "packages/beak_frontend/lib/src/auth/beak_auth_gate.dart:authRedirect"
```

| State | Where | What happens |
| --- | --- | --- |
| Guest | Any path except `/login`, `/register`, `/recover`, `/500`, `/maintenance`, `/coming-soon` | Redirect to `/login` |
| Signed in, `canAccessPanel: false` | Any path except those and `/403` | Redirect to `/403` |
| Signed in with access, panel locked | Any path except `/lock` | Redirect to `/lock`, see [Idle lock](#idle-lock) |
| Signed in with access | `/login`, `/register`, `/recover` | Redirect to `/` |
| Loading or failed | Anywhere | Stay on the URL. `BeakAuthGate` shows a loading label, or the error with Retry and Back to sign in. Protected content stays unmounted |

There is no return URL. A guest who opens `/orders/42` lands on `/login`, and after signing in lands on `/`: the screen mounted there, your `home:`, or the first destination. The panel forgets the page you came for.

The auth routes sit outside the shell and outside the gate. That keeps the form mounted while the state flips from guest to signed in, and it is why they render full page without a sidebar:

```dart title="packages/beak_frontend/lib/src/panel/beak_router.dart"
--8<-- "packages/beak_frontend/lib/src/panel/beak_router.dart:beakAuthRoutes"
```

`/login` is always there. `/register` and `/recover` need two things at once: `register: true` (or `recover: true`) on the config, and an adapter that supplies the matching flow. The default store supplies neither, so `register: true` or `recover: true` without an `adapter` throws a `BeakConfigurationException` when the panel starts. An adapter that lacks the flow leaves the route unmounted, and the address bar shows the not-found page. When a flow completes the page returns to `/login`. An adapter that signs the new account in moves on to `/` through the second row above.

Sign-in screens follow the panel locale. English and German ship with Beak.

## Sign out and switching accounts

With `auth:` set, the top bar ends in `BeakAccountMenu`: the signed-in account's initials, opening its name and email (`BeakAuthIdentity.displayName` and `.email`), the theme choice and sign-out. A panel that brings its own `BeakNavigation.userMenu` and no `shellActions` gets `BeakLogoutButton` in the top bar instead, so sign-out stays reachable. Once you set `shellActions` the top bar is yours, so you place it yourself: `BeakLogoutButton(adapter: ...)` takes the same adapter, and `beakDependencies(context)<BeakSessionStore>()` is the default one.

The default store clears its local session first, then asks the server to revoke the token. If the revocation fails, the visitor is signed out locally either way, and the token stays valid on the server until it expires.

A session that ends under an open form leaves without the "Leave this form?" question, whether the person signed out or the server answered 401. Nobody can save into a session that is over, and "Stay" would leave a signed-out visitor on a protected page. What was typed is kept only if the screen has a `drafts:` store.

Switching accounts is safe by construction. The shell is keyed by the identity id, so a different account gets a fresh tree and the previous account's open forms and drafts are disposed. The same account refreshing its permissions keeps its tree and its drafts.

## Bring your own backend

An adapter replaces the HTTP store when the session lives somewhere else: your own user service, an SSO library, Serverpod. It is the error boundary for authentication, so its operations return `BeakResult` and never throw transport exceptions into a widget:

```dart title="packages/beak_frontend/lib/src/auth/beak_auth_adapter.dart"
--8<-- "packages/beak_frontend/lib/src/auth/beak_auth_adapter.dart:BeakAuthAdapter"
```

The state it publishes is the sealed `BeakAuthState`: `BeakAuthLoading`, `BeakAuthGuest`, `BeakAuthAuthenticated(identity)` and `BeakAuthFailure(error)`. The identity is `BeakAuthIdentity(id:, displayName:, canAccessPanel:)`. Set `canAccessPanel` from your own permission rules, but prefer refusing the login outright: an account with `false` is parked on `/403`, where the page offers `Back to sign in`, which ends the session.

Registration and recovery are the same three-step flow (email, code, new password), each step a call on a `BeakEmailVerificationFlow`: `start(email:)`, `verify(code:)`, `complete(password:)`. The adapter's `registration` and `recovery` getters return a factory, so every mounted form owns a fresh flow and releases it in `dispose()`.

With an adapter, Beak registers no `BeakClient` and no `BeakSessionStore`. That has a price: every model must be bound to a data source of its own, or you pass one as `dataSource:`. Otherwise registration throws `External authentication requires bound models or a data source.` at startup.

### Serverpod

Inside a Serverpod workspace, Serverpod owns the session and Beak's screens sit on top. `ServerpodAuthAdapter` is the `BeakAuthAdapter`, and `serverpodBeakDataSource(dispatch)` is the data source, so Beak makes no HTTP requests of its own and sends no bearer token. The identity resolver is where `canAccessPanel` gets decided, from the token's scopes, and `beak.admin` is the scope that opens the panel:

```dart title="examples/serverpod/bookshop_admin/lib/src/bookshop_admin.dart"
--8<-- "examples/serverpod/bookshop_admin/lib/src/bookshop_admin.dart:bookshopAdminIdentity"
```

```dart title="examples/serverpod/bookshop_admin/lib/src/bookshop_admin.dart"
--8<-- "examples/serverpod/bookshop_admin/lib/src/bookshop_admin.dart:bookshopAdminPanel"
```

Grants, revokes and how long a revoked admin keeps working are on [Authentication and scopes](../serverpod/authentication.md).

## Idle lock

Set `idleLockTimeout` and the panel locks itself after that long without input. Leave it `null` and it never does. The lock needs an `auth:` config, because the timer is read from it:

```dart title="packages/beak_frontend/test/src/panel/beak_screen_routing_test.dart"
auth: BeakAuthConfig(
  adapter: _TestAuth(signedIn: true),
  idleLockTimeout: const Duration(seconds: 1),
  lockUserName: 'Aisha',
),
```

The timer covers every routed page, a full-screen form included. Pointer down, pointer move, scroll and any key press reset it, in dialogs and sheets too, so typing a long form does not lock the panel mid-sentence. When it fires, the router goes to `/lock`:

```dart title="packages/beak_frontend/lib/src/panel/beak_router.dart"
--8<-- "packages/beak_frontend/lib/src/panel/beak_router.dart:idleLock"
```

`/lock` shows the obers_ui lock screen with `lockUserName` (default: the panel title) and a password field. Whatever the visitor types goes to `onUnlock`, and a `true` answer sends them to `/`. Until then the panel stays closed: a request for any other page, the browser's Back button or a typed address, lands on `/lock` again. Signing out, or a different account signing in, ends the lock too. A refresh of permissions that fails or is still running does not. Beak ships no default check: an absent `onUnlock` rejects every password. What to verify is up to you, usually the password against your backend. Illustrative, with a stand-in for that check:

```dart
BeakAuthConfig beakAuth() => BeakAuthConfig(
  idleLockTimeout: const Duration(minutes: 10),
  lockUserName: 'Aisha',
  onUnlock: (password) async => password == 'let-me-in',
);
```

The lock is a curtain, not a door. It hides the panel from someone walking past, and Back cannot lift it. It does not end the session: the token stays in memory and stays valid on the server until it expires or the user signs out. Four details follow from how it is built:

- An open dialog or sheet is closed when the lock fires, and activity inside one keeps the timer from firing.
- A form with unsaved changes does not hold the lock back. The lock is a navigation, but it skips the "Leave this form?" question, because nobody is there to answer it. What was typed is kept only if the screen has a `drafts:` store; without one, the unsaved input is gone when the person unlocks.
- Unlocking lands on `/`, not on the page that was open.
- A wrong password shows obers_ui's own message, `Operation failed. Please try again.`, in English.

## Inside a host router

`BeakPanel` is a thin wrapper. It registers the dependencies, builds a `BeakAuthRouterRefresh` from the adapter (or the default store), and hands both to `createBeakRouter`:

```dart title="packages/beak_frontend/lib/src/panel/beak_panel.dart"
--8<-- "packages/beak_frontend/lib/src/panel/beak_panel.dart:panelRouting"
```

An app that already has a `GoRouter` assembles the same pieces itself: `registerBeakDependencies(config: ...)`, then `beakPanelRoutes(config, authRefresh: refresh)` for the shell and `beakAuthRoutes(config, authRefresh: refresh)` for the sign-in screens inside its own route list. To reuse Beak's redirect, give the router `refreshListenable: refresh` and `redirect: (_, state) => refresh.redirect(state.uri.path)`. The `authRefresh:` argument is how the idle lock closes and opens the panel: leave it out and the lock only navigates to `/lock`, which a later navigation can leave. If the host owns sign-in completely, skip `beakAuthRoutes`, pass `externalAuthentication: true` to `registerBeakDependencies`, and guard the shell with your own redirect. [Using Beak widgets standalone](../extending/using-beak-widgets-standalone.md) walks through that mount.

## Rules and limits

| Rule | What it means |
| --- | --- |
| No `auth:`, no gate | Without a config the panel renders for everyone. Nothing redirects to `/login`, and no idle timer runs |
| Sessions without a policy protect nothing | `authSessions` names the caller. `BeakServer` still defaults to allow-all until you pass a `policy` |
| The panel is not the boundary | A guest who reaches a page sees an empty shell at worst. The API refuses the data. Write the rules as [policies](../backend/auth-and-policies.md) |
| The default session lives in memory | Reloading the page signs the user out. The panel never calls `GET /api/auth/me` and stores no token |
| The default session expires on the server | `InMemoryTokenSessionStore` keeps a session for 12 hours from creation by default, and forgets all of them on restart. A request the server answers with 401 ends the session in the panel: it signs the user out and lands on `/login`. The API keeps its rules, so signing in again starts a fresh session |
| The sign-in field is a username or email | `BeakAuthViewModel.login` trims the identifier and only requires it to be non-empty, so a `BeakUserAccount` named `admin` signs in. Registration and recovery still check the address with `BeakEmail`, because they send a code to it |
| `canAccessPanel: false` parks the account on `/403` | The page offers `Back to sign in` for such an account, which ends its session, because `Back to dashboard` would redirect to `/403` again. Refuse such logins in the adapter when you can, as `ServerpodAuthAdapter` does |
| Register and recover need both switches | Config flag and adapter capability. Asking for either without an `adapter` throws at startup, because the default store has neither flow. An adapter that lacks the flow means no route and the not-found page, not a disabled button |
| Deep links are not remembered | Sign-in always ends on `/` |
| The lock is a UI lock | Token and server session stay valid. It covers every routed page, is not held back by a form with unsaved changes, and holds against the Back button, see above |
| `shellActions` removes the sign-out button | Add `BeakLogoutButton` yourself |
| One session authority | An adapter owns the session state. Do not copy its credentials into another Beak store |

## Verify it

The repo's tests cover the routes, the gate, the redirect and the lock. From `packages/beak_frontend`:

```console
$ flutter test test/src/auth test/src/panel/beak_screen_routing_test.dart test/src/panel/beak_idle_lock_test.dart
a 401 from the API signs the panel out
auth routes login always mounts; register/recover follow config
idle lock the lock route renders the lock screen
idle lock the panel auto-locks after the idle timeout
All tests passed!
```

The generated path, in a scratch project made with `beak create demo --no-pub --beak-path <repo>`, after `beak eject auth` and `beak prepare`:

```console
$ beak prepare
1 model · 0 resource classes · 0 screens · 1 override
$ grep -n "auth" lib/beak/panel.g.dart
8:import '../auth.dart' as auth;
23:    auth: auth.beakAuth(),
```

Three behaviours have a test of their own. `test/src/auth/unauthorized_test.dart` drives the default store through a mocked HTTP client, with `auth: const BeakAuthConfig()` and no adapter: the person signs in as `admin`, the first query is answered 401, and the panel sends `POST /api/auth/logout` and ends on the sign-in page. `test/src/panel/beak_idle_lock_test.dart` uses a signed-in fake adapter, a one-second timeout and the default note resource:

```console
$ flutter test test/src/panel/beak_idle_lock_test.dart
an idle list locks the panel
a form with unsaved changes does not hold the lock back
a full-screen form locks too
activity keeps a full-screen form open
All tests passed!
```

The second line is a normal create form with typed text: the router reaches `/lock` and no "Leave this form?" dialog opens. The third is a `fullScreen: true` create form left alone for two seconds.

## Reference

Import `package:beak/panel.dart`. The server types are in `package:beak/server.dart`.

```dart title="packages/beak_frontend/lib/src/panel/beak_auth_config.dart"
--8<-- "packages/beak_frontend/lib/src/panel/beak_auth_config.dart:BeakAuthConfig"
```

| Field | Type | Default | Meaning |
| --- | --- | --- | --- |
| `adapter` | `BeakAuthAdapter?` | `null` | Session authority. `null` uses the registered `BeakSessionStore` over HTTP |
| `register` | `bool` | `false` | Opt in to the adapter's registration flow |
| `recover` | `bool` | `false` | Opt in to the adapter's password recovery flow |
| `idleLockTimeout` | `Duration?` | `null` | Inactivity before the router goes to `/lock`. `null` never locks |
| `lockUserName` | `String?` | panel title | Name on the lock screen |
| `onUnlock` | `Future<bool> Function(String password)?` | `null` | Checks the unlock password. `null` rejects every password |

`allowsRegistration` is `register && adapter?.registration != null`, and `allowsRecovery` is the same with `recover` and `recovery`.

| Symbol | Kind | What it is |
| --- | --- | --- |
| `BeakSessionStore` | class | Default adapter. `state`, `session`, `token`, `isSignedIn`, `signIn`, `login`, `logout`, `signOut`. `refresh` does nothing |
| `BeakAuthState` | sealed class | `BeakAuthLoading`, `BeakAuthGuest`, `BeakAuthAuthenticated`, `BeakAuthFailure` |
| `BeakAuthIdentity` | class | `id`, `displayName`, `canAccessPanel` (default `true`) |
| `BeakEmailVerificationFlow` | interface | `start`, `verify`, `complete`, `dispose` |
| `BeakAuthGate` | widget | Renders its child only for a signed-in account with access |
| `BeakAuthRouterRefresh` | `ChangeNotifier` | `redirect(String path)` and the refresh signal for a `GoRouter`, plus `locked`, `lock()` and `unlock()` for the idle lock |
| `BeakAuthPage`, `BeakAuthMode` | widget, enum | The sign-in, registration and recovery screens; `login`, `register`, `recover` |
| `BeakAccountMenu` | widget | The default account menu: initials, name, email, theme choice and sign-out |
| `BeakLogoutButton` | widget | Sign-out button for an adapter |
| `beakAuthRoutes`, `beakPanelRoutes`, `createBeakRouter` | functions | Routes for a host router, and the full router |
| `registerBeakDependencies` | function | Registers the client, session store and data source. `externalAuthentication: true` skips the first two |
| `BeakAuthSessions`, `BeakUserAccount`, `hashBeakPassword` | server | Accounts, and the password hash under a secret |
| `TokenSessionStore`, `InMemoryTokenSessionStore` | server | Where sessions live; the in-memory one takes a `sessionTtl` |

## Continue reading

- [Maintenance and coming soon](maintenance-and-coming-soon.md): the two pages a guest can reach without signing in.
- [Auth and policies](../backend/auth-and-policies.md): what a signed-in account may read and write, decided on the server.
- [Authentication and scopes](../serverpod/authentication.md): the same screens over Serverpod's sessions.
- [Using Beak widgets standalone](../extending/using-beak-widgets-standalone.md): mounting the panel routes in a router you own.
