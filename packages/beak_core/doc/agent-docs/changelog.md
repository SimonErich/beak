# Changelog

All notable changes to Beak are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and Beak aims to
follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html) from `1.0.0`.
Until then the API is not frozen and the wire format is: a change to the query
spec, the commit and receipt JSON or the tunnel envelope is a breaking release.

Three things to know before you read on:

- **Lockstep.** `beak`, `beak_core`, `beak_backend`, `beak_frontend`,
  `beak_cli`, `beak_test`, `beak_image`, `beak_storage_s3`, `beak_storage_ftp`,
  `beak_serverpod`, `beak_serverpod_flutter`, `beak_serverpod_generator`,
  `beak_serverpod_server`, `beak_theme_gabel` and `beak_test_flutter` share one version, `0.9.0`, and
  are released together. Each package's own `CHANGELOG.md` points back to this file. The
  vendored `worm*` packages keep their own `0.1.0` line and are not part of a
  Beak release.
- **The obers_ui pin must be fetchable, and current.** `beak`, `beak_frontend`,
  `beak_theme_gabel` and `beak_test_flutter` depend on obers_ui by git commit
  (`2b99629135f1939567fc5e2351824196d86c4c34`). Any `melos bootstrap`, and any
  project that resolves Beak from git, needs that commit to exist on
  `github.com/SimonErich/obers_ui`. It does, and it contains the components the
  panel uses (`OiPageLayout`, `OiFilterChip`, `OiCapacityIndicator`,
  `OiFieldLabel`, `OiIcon.raw` and the compact sidebar). To work against a local
  checkout instead, run `melos run link-obers-ui`, and go back to the pin with
  `melos run unlink-obers-ui`; `test/obers_ui_pin_test.dart` keeps every copy
  identical.
- **Nothing is tagged yet.** A scaffold written by `beak create` pins
  `ref: v0.9.0`, so until that tag exists use
  `beak create --beak-path <repo root of a checkout>` (absolute; `packages/<name>`
  is appended) or `--beak-ref <branch>`.

## [0.9.0] - Unreleased

The first release of the `beak*` packages. "Breaking" below means it changes or
removes something the pre-release line (`0.0.x`, the tree before the 0.9
cleanup) had. Where a break has a replacement, the entry names it, and the
migration table at the end collects the common ones.

### Added

#### Design and theming

- Gabel brand colors: `GabelTheme(primary:, secondary:, highlight:, neutral:,
  success:, warning:, danger:)` re-derives the seeded groups in OKLCH through
  obers_ui's `OiBrandPalette` and keeps the rest hand-tuned;
  `GabelTheme.palettes(light:, dark:)` takes explicit palettes. `GabelPalette`
  (`.light()`, `.dark()`, `.brand(...)`) holds an `OiSemanticColors` plus the
  status roles, and the theme installs it as `OiThemeData.semanticColors`.
- `GabelRailMark`, the lettered tile at the top of the rail, in the theme's
  rail colors.
- Gabel themes dialogs, toasts, tooltips, context menus, avatars, selects and
  date pickers; ghost and destructive buttons follow the palette; the sidebar
  lifts its selected item with `shadow-xs` and uses the caption role for group
  labels.
- `BeakAccountMenu`: a signed-in panel shows the account's initials in the top
  bar, opening its name, email, the theme choice and sign-out; a panel with its
  own `userMenu` keeps a sign-out button.
  `BeakAuthIdentity.email`; `runServerpodBeakAdmin(account:)` names the account.
- `BeakNotFoundPage`: an unmatched location renders inside the shell with
  search, the way home, suggested destinations and a copyable reference; a
  signed-out visitor gets a plain page back to sign-in.
- `BeakActionMenu`: more than three global actions on a list become one
  labelled menu instead of unlabelled icons.
- `BeakMetricBlock(caption:, comparisonLabel:, featured:, route:)`; the card
  shows its icon in a tile, the value at 28/32 with subtle decimals, and a
  fixed-height placeholder while loading.
- `BeakCardBlock(link:)` with `BeakBlockLink`; `BeakTableBlock(shrinkWrap:)`;
  `BeakScreen(heading:)`.
- `BeakFormatPolicy.percent(precision:)`.
- `BeakRelativeDate` (`now`, `today`, `startOfWeek`, `startOfMonth`) with the
  field predicates `onOrAfter`, `before` and `within`, and
  `BeakFieldFilter.relative`: a filter operand resolved each time the filter is
  read or sent, so "this week" stays current in a panel left open. The wire
  format is unchanged.
- `BeakScreen(heading:)` with `BeakScreenHeading`, built hourly. A
  `BeakScreenView` rebuilds its body when the calendar day changes, and the
  attention card and bell load again.
- `BeakAttentionSource`, `BeakAttentionBlock` and `BeakNavigation(attention:)`:
  what needs someone to act, as toned rows on a dashboard card and behind a
  bell with a count in the top bar, from one list of sources; a source the
  account may not read is left out. `BeakNavigation(help: BeakHelp(...))`
  adds a help button with the panel's keyboard shortcuts.
- `BeakSummaryPresentation.ranking` and `.agenda`;
  `BeakSummaryBlock(groupRelation:, emptyGroupLabel:, rankedRows:)`;
  `BeakSummaryLegend.color` is optional. Summary series take the theme's chart
  colors; count bars get whole-step axes.
- A to-one `link()` whose target is named through its translations shows the
  translated name; `BeakFormWidget(relationLoads:)`.
- `BeakTableBlock(paginated: false)` for a one-page preview without page
  controls.

#### Shell and screen details

- The top bar names the current page; the sidebar header keeps the
  workspace. The shell names a record through its translated name and formats
  a date display column; a record page publishes the record it loaded
  (`BeakShellPageScope.recordSink`), so the shell does not fetch a translated
  model a second time.
- `BeakCalculated.field` and the metadata aside show their label above the
  value; a read-only enum badge hugs its text.
- List search waits 250 ms after typing before it queries; Enter searches at
  once.
- Framed screens use 16 px gutters below 700 px; the aside toggle is
  localized.

#### Labels

- Label files: `labels:` in `beak.yaml` points at ARB files with path keys
  (`placedOrder.email`, `*.sortOrder`, `orderStatus.pending`,
  `placedOrder.actions.cancel`, `.hint`). `beak prepare`, `beak generate` and
  `beak doctor` resolve them the same way and write every language onto the
  generated models. A key that names nothing fails with the nearest real key;
  a key missing in one language fails; `require: shown` fails on a shown field
  without a label. `@Resource(labelKey:)` files a model under another key.
- `BeakColumn.translations` and `.hints`, `BeakRelationship.translations`,
  `BeakEnumColumn.valueTranslations` and `BeakModel.labels`
  (`BeakModelLabels`) with `singularLabel`, `pluralLabel`, `actionLabelOf` and
  `actionDescriptionOf`. Every label is read when shown, in the panel's
  `BeakLabels.language`.
- `BeakLocalizedPanel` builds the configuration in a context that holds the
  app's localizations; `runServerpodBeakAdmin` takes `locale`,
  `supportedLocales`, `localizationsDelegates` and passes `context` to
  `config`.
- `BeakTableScreen.standard`, `BeakCalculated.field`, `model.recordLink()`,
  `translationsForm(presentation: BeakRelationTablePresentation.rows)`,
  `BeakTab.general`, `BeakTab.details` and `BeakCard.general`.
- `beakLocalizedRouteSweep` and `BeakSignedInAuthAdapter` in
  `beak_test_flutter`.

#### Serverpod

- Existing application integration: `BeakServerpodEngine` accepts live `admit`,
  identity generation and request/error logging callbacks. The stock scope
  check and Session logging remain the defaults.
- `BeakServerpodEngine.pruneReceipts(session, olderThan: cutoff)` exposes the
  existing graph receipt retention service to host maintenance jobs.
- `BeakScreen.canAccess` guards custom page navigation, command search, routes
  and rendering. `BeakVisibilityBlock` conditionally mounts dashboard subtrees.
  Both rendering guards track signal reads for live access revocation.
- `BeakTableBlock.tableColumns` reuses the resource table's presentation columns,
  including localized headings, templates and automatic relationship loads.
- Relation-only input schemas with `@BelongsTo` are accepted by schema discovery.
- `executeOperation` delegates an authorized graph write to an existing domain
  use case in the save transaction. Handled writes skip ordinary SQL while
  preserving validation, scopes, revision locks, dependent identities and
  replay receipts.
- `BeakSaveOperationWrite.withValues` lets a trusted server hook derive registered
  scalar values before stock persistence. Input authorization still runs first;
  the result is checked for valid columns, values, scope and immutable identity.
- Creation forms ignore `editableWhen` until a record is saved, while derived,
  snapshot and action-controlled fields remain locked. Unchanged stored foreign
  keys no longer require read access to unrelated resources during an edit.
- Draft controllers retain hidden model-derived columns while command inputs
  remain limited to editable fields. Derived previews do not mark a pristine or
  successfully saved form dirty, so save navigation still completes when a
  server-owned revision is recalculated after a receipt. User edits, editable
  suggestions and invalid input still participate in unsaved-edit tracking.
- Owned-row background validation waits for loaded field permissions and omits
  server-owned values. Read-only fields do not trigger write validation.
- Long translated model-action labels fit narrow
  forms and confirmation dialogs without painting beyond their button.
- Owned-row and related-record editors use the native scrollable form dialog,
  keeping actions visible when fields exceed the viewport.
- Closing owned-row, related-record and option dialogs after their parent form
  unmounts cannot restore a disposed draft.
- Ordinary form controls wrap on narrow headers, including localized save and
  cancel labels; wizard rail controls retain their distributed footer layout.
- Nested relation creation buttons fit narrow cards and use the panel language.
- Form command buttons and input surfaces preserve configured action labels and
  descriptions. Registered model actions retain authority over permissions,
  eligibility, typed input and execution.
- Native form dialogs, exact-code inputs and inspector controls translate their
  Apply/Close labels and default action confirmation through panel localization.
- Composed-list URL acknowledgments preserve newer search edits and caret state.
  Frame updates write the latest query; external navigation still restores
  bookmarked views and cancels obsolete pending writes.
- PostgreSQL grouped summaries preserve numeric string results such as
  `SUM(bigint)` instead of silently omitting their groups. Malformed numeric
  results raise a query error.
- Semantic UUID search uses validated full-identifier equality, including
  relationship paths; mixed text searches retain escaped substring matching.
  This avoids applying PostgreSQL `ILIKE` to native UUID columns.
- Explicit empty-string schema defaults infer `BeakRequired(allowEmpty: true)`;
  null remains invalid and additional field rules still apply.
- `@Resource` and `BeakModel` support configurable creation, update and deletion
  timestamp keys plus an optional boolean deletion flag. Generated metadata,
  form revision guards, queries, relations, summaries, delete and restore use
  the same keys. JSON columns normalize database objects and arrays to the
  existing document-text wire representation.

- **Admin app in a Serverpod 4 workspace.** `beak_serverpod_server` runs Beak's
  stock Shelf API inside the Serverpod server, behind one gated endpoint method,
  on Serverpod's own database session. `BeakServerpodEngine` runs the pipeline in
  memory, `BeakAdminGate` puts `requireLogin` and the `beak.admin` scope in front
  of the endpoint, `ServerpodSessionAdapter` is a worm adapter on `session.db`
  (savepoints for nested transactions, typed error mapping), and commit receipts
  live in a Serverpod-owned table (`beak_commit_receipt`). A policy is required:
  there is no allow-all default. Only `/api/**` (minus `/api/auth/**`) is
  reachable, and only `content-type`, `accept`, `if-unmodified-since` and
  `x-beak-request-id` travel.
- `beak_serverpod`: tunnel envelope v1 and an HTTP client over it.
  `beak_serverpod_flutter`: `ServerpodBeakHttpClient` and a data source over the
  tunnel; it handles the sealed Serverpod client exceptions.
- **Client bridge.** `beak_serverpod` holds `ServerpodResource`,
  `ServerpodDataSource` and generated-model codecs so a panel can read and write
  through an existing Serverpod client. `beak_serverpod_generator` generates the
  typed resources from a Serverpod client.
- `examples/serverpod`: a Serverpod 4.0.4 workspace with an admin for `Author`
  and `Book` (see Examples below).
- `beak_backend`: `BeakFrameworkTables`, so the receipts table can be owned by
  another migration system, and an allowlist so only declared columns are
  selected, returned or stored in receipts.
- `sqlite3 ^3` in `worm_sqlite` and `beak_cli`, which Serverpod needs. The pinned
  Serverpod 4.0.4 CLI wrapper lives in `tool/serverpod_cli_4`.

#### beak generate

- `beak make:definition <Model>` writes a read-only definition class from a
  Serverpod model: typed fields, relations, read-only timestamps and version,
  copied Serverpod docs and the `part` directive. Relations need their target
  definition first; `--area` picks the folder when `beak.yaml` names more than
  one.
- `beak generate` reads a Serverpod server's `*.spy.yaml` models, the newest
  `definition_project.json` migration and the definition classes of the
  admin's pure-Dart definitions package, one `@Resource` + `@ServerpodModel`
  class per exposed model, whose fields are the allowlist. It writes a
  `*.beak.dart` part next to each class and `lib/src/generated/models.dart`
  (`<prefix>Models`, `create<Prefix>Registry()`), `enums.dart` and
  `writes.dart` (`enum <Prefix>Write`, one value per writable model).
- `package:beak_serverpod/schema.dart`: `@ServerpodModel(area:, list:,
  create:, update:, delete:, commands:, access:, reason:, restoreKey:)`,
  `@ServerpodModel.editable()`, `@CommandInput`, `@ReadOnly`,
  `@Hidden(defaultValue:)` and `BeakHandling` (`off`, `stock`, `derived`,
  `custom`). Every write is `off` until opened; a custom `list` narrows the
  rows a list, a count, an export and opening a record reach.
- Every declared field is checked against Serverpod: it exists, is stored and
  not a secret, has Serverpod's type and `?`, and a relation has Serverpod's
  kind and an exposed target. A stock create must fill every required field,
  and a library needs its `part` directive and the `generated/writes.dart`
  import. Keys, timestamps and soft-delete fields are always exposed.
- With `generate.handlers`, the server gets one abstract handler class per
  model that runs custom code (`OrderHandler`, with typed `OrderWrite` and
  `OrderValues` extension types and one method per custom operation and
  command) and the `<Prefix>Handlers` aggregate, which requires each of them.
- `beak.yaml` gains strict `serverpod:` and `generate:` sections
  (`definitions`, `handlers`, `prefix`, `roles`, `areas`, `conventions`).
- `--check`, orphan deletion (refusing files without the generated header), an
  inputs stamp, `beak prepare` integration and a `beak doctor` check.

#### Panel APIs

- `BeakPanelAccess` replaces the principal bridge: `can`, `canRead`, `has` and
  `canAction` answer from the signed-in principal, and a `BeakPanelAccessScope`
  refreshes every dependent widget when the roles change.
- `BeakResource.standard(model, title, columns:, form:, tabs:, filters:,
  header:, readOnly:)` declares the conventional list, detail page and forms.
- `BeakPanelConfig.defaults` (`BeakListDefaults`) gives the whole panel one
  list shape.
- `BeakLabels` localizes enum values, column labels and model commands in every
  table cell, filter, form input, export and confirmation.
- A detail page shows the model's metadata aside by default
  (`showMetadataAside: false` opts out).
- `BeakRelatedList`, `toMany.readOnlyRows`, `toMany.translationsForm` and
  `toOne.link` cover the repeated relationship screens.
- `BeakTableBlock.onRowTap` receives the row's context and opens the record by
  default.
- `runServerpodBeakAdmin` boots the whole Serverpod admin (path URLs, session,
  roles, tunnel data source) in one call.
- `beakRouteSweep` in `beak_test_flutter` mounts a panel at several widths and visits
  every visible route.
#### Server APIs

- `BeakPolicies.admitted(registry, scopes:)` derives each rule from the model's
  permissions, admission and capabilities; a model's capabilities are enforced
  for every policy by the router and the graph commit service.
- `BeakWriteBindings<W>` maps a generated write binding to a
  `BeakWriteHandler`: stock persistence, a server-side stamp, or domain writes
  with `otherwise: BeakUnmatched.refuse`. `BeakSaveOperationWrite.persisted(id)`
  reads the row a use case wrote back in the same transaction, and
  `BeakSaveOperationContext.merged` / `requireCommandOnly()` support commands.
- Soft-deleted rows with an `admission.restoreKey` are restored by a stock
  create instead of duplicated.
- `BeakServerpodEngine.admitted(models:, handlers:, principal:, ...)` takes
  the generated `BeakServerpodHandlers`: their write bindings and row scopes.
  A handler receives a `BeakServerpodWrite` (`session`, `transaction`, `kind`,
  `principal`, `id`, `uuid`, `values`, `changes`, `existing`, `arguments`,
  `runs`); `BeakServerpodValues.uuid`, `beakServerpodCommands` and
  `beakServerpodRefused` back the generated code.
- `BeakTreeRule` keeps a small tree a tree: cycles, delete-with-children or
  references, repeated sibling values and over-deep moves are refused inside
  the save transaction, after locking the tree's rows in a deadlock-free order.
- `BeakServerpodEngine.admitted(...)` composes the registry, policy, write
  bindings and tree rules in one call; `mapException` maps host failures;
  `pruneExpiredReceipts(session)` deletes commit receipts older than 30 days.
- `BeakException.fromCode(BeakErrorCode, message)` is the seam that turns a
  host's own failure category into the exception family, so a use case throws
  one type the error mapping already understands.
- `BeakCommitOptions` holds the commit settings in one object: `preparePlan`,
  `finalizePlan`, `executeOperation`, `writes` (a `BeakWriteBindings`), `trees`,
  `mapException`, `graphOnly`, `tables` (a `BeakFrameworkTables`) and
  `maxStagedReceipts`, with `copyWith`. `beakApiRouter`, `BeakServer` and
  `BeakServerDefaults.build` take it as `options:`. A parameter passed next to
  it wins over the same field, and `writes` together with `executeOperation`
  throws a `BeakConfigurationException`. With `writes:` the router validates the
  bindings against the registry and runs each operation through its handler.

#### Command line

- `beak.yaml` takes `theme.preset` (`standard` or `gabel`). With `gabel`,
  `beak prepare` writes `theme: GabelTheme()` and its import into
  `lib/beak/panel.g.dart` and `beak eject main` keeps it. `beak prepare` and
  `beak doctor` refuse it until the pubspec depends on `beak_theme_gabel`, and
  when `lib/theme.dart` also sets the theme. `beak init` names the package a
  preset in an existing `beak.yaml` needs.
- `beak init` adds Beak to an existing Flutter app: the dependency, `beak.yaml`,
  an authored entrypoint and a `.gitignore` block. It is idempotent and keeps
  comments. `--entrypoint`, `--beak-ref`, `--beak-path`, `--[no-]example` (off by
  default), `--[no-]pub` and `--dry-run` shape it.
- `beak introspect --ownership adopt|external` (adopt is the default). Adopt
  writes a baseline migration that changes nothing on the database it was read
  from and builds the tables on an empty one. External marks the resources
  `managesSchema: false` and writes no migration; foreign migration tables switch
  to it, and a Serverpod database is refused. `--save-url` writes `DATABASE_URL`
  into `.env`. `beak introspect` also accepts text columns as the display column,
  preferring `name`, `title`, `label`, `email`, then `code`.
- `BeakBaselineMigration` and `BeakIrreversibleMigrationException` in
  `beak_backend`. Discovery counts what a baseline lists, so `beak prepare`
  writes no create-table migration for adopted tables.
- `beak.yaml` `panel.entrypoint`: `beak prepare` never writes `lib/main.dart`,
  `beak doctor` walks the panel from it, and `beak dev` prints the matching
  `flutter run`.
- `beak migrate [status|up|down|fresh|refresh]` with `--pretend`, `--steps`,
  `--seed`, `--force` and `-- <worm args>` (`migrate up --steps N` runs the
  next N migrations; `--step` stays a hidden alias), and
  `beak seed --class/--env/--force`. Both run the project's own
  `bin/migrate.dart`, show its output and return its exit code
  (`BeakCliEnvironment.runInteractive`).
- `beak create --authored` writes a `lib/main.dart` the project owns: a
  `BeakPanel(resources: [...])` that `beak prepare` never rewrites, a
  `NoteResource` and a smoke test that pumps `buildPanel(dataSource:)`. Plain
  `beak create` still generates the panel. Also new: `--[no-]example`,
  `--[no-]pub`, `--skills claude,agents,cursor|none` and `--beak-ref <ref>`.
  `create` runs `flutter pub get` first and installs the workflow skills.
- `beak eject main` switches a project from the generated entrypoint to an
  authored one, listing every resource the generated panel showed, in the same
  order, and un-ignoring `lib/main.dart`. With a `lib/panel.dart` override or
  non-default `beak.yaml` sidebar settings it writes
  `BeakPanel(config: BeakPanelConfig(...))` instead, so nothing on screen
  changes. It warns about each resource class whose model it cannot tell.
  `beak eject resource <table>` writes a `BeakResource` subclass to
  `lib/resources/<table>/<name>_resource.dart`, seeded from the table's
  `beak.yaml` icon, label and section, and refuses a table marked `hidden: true`.
- The generated panel (`lib/beak/panel.g.dart`) uses any `BeakResource` subclass
  under `lib/` (public, not abstract, an unnamed constructor that needs no
  arguments) in place of the default resource of the model whose table matches.
- `beak --version`, and `executables: {beak: beak}` in the pubspec, so
  `dart pub global activate --source path packages/beak_cli` puts `beak` on
  `PATH`. `beak create --beak-ref <ref>` pins the scaffold's git dependency;
  the default is `v0.9.0`, derived from `beakCliVersion`.
- `beak prepare` on a package of schema classes on its own (a package that
  depends on `beak_core` but not on `beak`, `beak_frontend` or `beak_backend`,
  such as the shared models package of a Serverpod workspace). It writes the
  `*.beak.dart` parts and `lib/beak/registry.g.dart` and nothing else; `beak
  doctor` checks what applies; `beak agents` and `beak docs` skip it with one line.
- `beak doctor` warns for every `BeakResource` subclass that an authored
  `lib/main.dart` does not list, naming the class and its file, and has an
  `agents` check group. The generated `bin/serve.dart` shuts down cleanly on
  SIGINT and SIGTERM, which also stops the host-scheduled outbox. A YAML syntax
  error in `beak.yaml` reports file, line and column and exits 1.
- `beak introspect` writes `lib/resources/<table>/models/` by default; `--out`
  still writes flat. `make:resource` prints the registration line for an authored
  project.
- Schema classes may declare `static BeakPermissions get permissions` and
  `static Set<BeakOperation> get capabilities`; the generated model forwards
  both. `beakStorageRegistry()` in `lib/server.dart` is wired into the generated
  host even when the file declares no `beakServer` override.
- `beak make:migration --force` and `beak introspect --force` replace a file that
  exists; without them both stop and name it. `--fields` takes the kind `double`.
  The generated host orders create-table migrations behind the tables their
  foreign keys point at, and a generated entrypoint that meets a refused setting
  (`PORT`, `DATABASE_URL`, a storage variable) prints one line and exits `78`
  (`BeakServeHost.configurationExitCode`).
- `beak prepare` says when a project has no models yet, refuses a directory that
  is not a Beak project, checks that a schema class declares its `part`
  directive, and reports with the file and the fix a bare `@Image()` or
  `@FileField()` (both need a `storagePath`), more than one `@Display`, and a
  field named like a member the typed record view owns (`record`, `summary`).
- `beak doctor` fails on a schema issue and on a migration that imports a file
  that no longer exists, warns about panel wiring that an earlier generated
  entrypoint left behind, and names the remedy for each kind of drift.
  `BeakCliEnvironment.processEnvironment` is the shell's environment, so a
  `DATABASE_URL` in the shell wins over `.env`.

#### Coding agents

- `beak agents` keeps a managed block in `AGENTS.md` between
  `<!-- BEGIN:beak-agent-rules -->` and `<!-- END:beak-agent-rules -->` (and a
  `CLAUDE.md` that imports it), pointing agents at the docs of the Beak version
  the project resolved. It never touches anything outside the markers, works in
  pub workspaces and is idempotent. `--check`, `--dry-run`, `--print`, `--force`
  and `--remove` are the switches; `beak.yaml` gains an `agents:` section
  (`instructions`, `docs`, `skills`). Four templates (standalone, embedded,
  Serverpod admin, workspace root), each under 2 KB.
- `beak docs` copies the docs bundle of the resolved `beak_core` to
  `.dart_tool/beak/docs`. `beak create`, `beak prepare` and `beak init` refresh
  the files.
- `melos run agent-docs` builds that bundle from `docs/` into
  `packages/beak_core/doc/agent-docs`: snippet includes expanded, admonitions and
  tabs flattened, links pinned to the release tag, plus a manifest, `SUMMARY.md`,
  `llms.txt` and this changelog. `melos run check-agent-docs` fails when the
  committed bundle is stale.
- Eighteen workflow skills, installed by `beak agents` and versioned with the
  packages. `beak` ships eight: `beak-add-resource`, `beak-evolve-schema`,
  `beak-adopt-database`, `beak-add-business-rule`, `beak-secure-api`,
  `beak-upgrade`, `beak-serverpod-add-model` and `beak-serverpod-bind-write`.
  `beak_frontend` ships nine: `beak-frontend-build-screens`, `-add-action`,
  `-add-detail-screen`, `-add-export`, `-add-form`, `-add-list`, `-add-page`,
  `-add-wizard` and `-theme`. `beak_serverpod` ships `beak-serverpod-setup`. A
  project that depends on `beak` gets 17; the Serverpod one arrives with
  `beak_serverpod`. `tool/published_skills.dart` validates them.
- The repository has its own `AGENTS.md` for contributors, and the examples have
  `AGENTS.md` and `CLAUDE.md`.

#### Documentation and repository

- The documentation site is rebuilt: seven tabs (Start, Learn, Guides,
  Serverpod, Reference, AI directory, Contributing), 186 pages, published to
  GitHub Pages. `tool/check_docs.dart` checks front matter, nav labels, section
  indexes, headings per page type, quoted snippets, backticked repo paths and
  that no published address stops working; `--release` fails while any page is a
  draft. `/llms.txt`, `/llms-full.txt` and a Markdown twin of every page are
  generated. Docs tooling is pinned in `docs/requirements.txt`.
- LICENSE and README for the `beak` umbrella package, README for `beak_test`,
  LICENSE and CHANGELOG for every `beak_serverpod*` package.
- Per-package `README.md`s, workspace `LICENSE` (Apache-2.0), `NOTICE`,
  `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md` and the architecture
  pages under `docs/architecture/`.
- `public_member_api_docs` lint enabled workspace-wide; every public API carries
  dartdoc, with usage examples on the primary user-facing types.
- `melos run unlink-obers-ui` goes back to the pinned obers_ui, which
  `link-obers-ui -- --unlink` could not. `melos run guard-hooks`
  (`tool/check_hook_widgets.dart`) fails a `StatefulWidget` or `State` in any
  package's `lib/`, and `check-agent-docs` runs inside `melos run analyze`. The
  docs workflow builds the agent bundle and, for a `v*` tag, checks it with
  `--release`. `tool/check_docs.dart` also checks snippet marker lines,
  line-range includes and routing scope, and the web guard walks both
  `schema.dart` libraries and the Serverpod libraries. CI gains the jobs
  `install-smoke`, `showcase-web`, `foodio-web`, `serverpod-example` and
  `serverpod-admin`.
- CI sets Flutter, the pub cache, melos and the pub git cache up in one
  composite action, `.github/actions/setup-beak`, and the three web builds are one
  matrix job. The docs workflow holds `contents: read` at the top and grants
  `pages: write` and `id-token: write` to the deploy job only. Dependabot watches
  the workflow actions weekly, and `.github/CODEOWNERS` names the maintainer.

#### Examples

- `examples/showcase` (the Aviary): all 47 block types on six pages, all 13
  column kinds on one specimen model and all four relationship kinds (including
  a many-to-many pivot), with soft deletes, timestamps and semantic fields. Three
  matrix tests switch exhaustively over the sealed hierarchies with no default
  branch, so a new block, column or relation kind fails to compile until the
  example shows it. Authored panel, SQLite, API on port 8082.
- `examples/serverpod`: a real Serverpod 4.0.4 workspace with a Beak admin for
  `Author` and `Book`. The server runs Beak's API behind one endpoint that needs
  a login and the `beak.admin` scope, with a deny-by-default policy and a
  server-only column that never leaves the database. Tests cover worm's adapter
  contract and Beak's data-source contract over the Serverpod session adapter,
  gate, leak, path and forgery cases, widget tests with a fake dispatch, and a
  live test against a running server on embedded Postgres.
- `examples/clean_beak_config` (the shop) and `examples/foodio-adminpanel`, the
  Gabel food-ordering admin: 48,213 persisted demo orders that exercise catalog
  ordering, inclusive VAT, voucher snapshots, delivery capacity, company budgets,
  approvals, invoices, append-only notes and persistent demo payment and message
  effects. The shop stores every amount as an exact `BeakDecimal` declared with
  `BeakSemantic.money`. Foodio's order resource is split into `list/`, `forms/`
  (with named wizard steps), `details/`, `presentations/`, `dashboard/` and
  `actions/`.
- The shop's fulfillment policies and product galleries, with additive
  migrations, seed data and responsive forms; Shop Operations, live receivables,
  variant staging, activation bulk actions and category imports as supported
  custom extension points.

#### Authoring in beak_core

- Semantic model metadata and generated typed helpers for email, URL, phone,
  slug, UUID, secret inputs, calendar dates, times, durations, exact decimals and
  money, percentages, quantities, file sizes, primitive lists and embedded
  objects.
- Shared model value lifecycles, named business actions and edit and delete
  guards, generated from schema behavior and enforced by graph commits. Typed
  candidate graphs, inverse dependency recalculation, field capabilities and
  server field-access enforcement across reads, queries, writes and receipts.
- Typed helpers so preparers and effects never spell a table or column name:
  `BeakRecordRef.of/draftOf/isOf`, `BeakModel.record`, `BeakScalarField.to`,
  `BeakToOneField.linkTo`, `BeakFieldValue` and `BeakFieldLink` build and check
  references and values; `BeakSaveOperation.create/sets/isVia`,
  `BeakCandidateNode.isOf/changedColumns` and
  `BeakCandidateGraph.writeAll/restore` read and adjust a candidate graph;
  `BeakDataSource` gains `find`, `findWhere`, `insert` and `patch` by model.
- Generated field roots are clean under Dart 3.12: `BeakXFields` has a
  no-argument constructor and a positional `.via(model, path)`.
- A byte-for-byte pinned wire-format test for `BeakSummarySpec` and
  `BeakSummaryResult`, plus decode tests for absent and null optional keys and
  int and double summary values.
- `rules: [BeakMaxLength(n)]` on a `String` field now also sets the stored column
  length, and `BeakMin` and `BeakMax` on an `int` field also set the column's
  `min` and `max`. When several apply, the tightest bound wins.
- Shared conditional, cross-field and collection validation; debounced unique
  and existence preflight checks; authoritative write checks and inferred unique
  indexes. Automatic choice controls, nullable booleans, dynamic product
  attributes, paired ranges, shared formatting and CSV policies, and model-driven
  defaults.
- Shared attribute descriptors, bounded variant-matrix previews, typed CSV
  imports and bulk-edit previews with per-record receipt recovery.
- Per-export typed columns and formats, including date patterns, currency minor
  units and enum labels. Schema `@EnumLabels` preserves readable labels across
  generated views without changing stored enum identifiers.
- `BeakInternalException` (`internal`), `BeakPayloadTooLargeException`
  (`payload_too_large`) and `BeakTransportException` (`transport`) join the
  sealed `BeakException`. `BeakPagination.maxPerPage` (200) is the largest page a
  server serves.
- `beakLikeEscape`, `beakEscapeLike` and `beakLikeRegExp` build and evaluate
  `LIKE` patterns with one escape character on every database, and worm's
  `Predicate.escape` states it in the SQL.
- Exact money sums: `BeakModel.sumDecimal` and `avgDecimal`,
  `BeakSummaryMeasure.sumDecimal`, `BeakSummaryRow.decimalOf`,
  `BeakScalarField<BeakDecimal>.avg`, `.scale` and `.exactColumn`,
  `BeakDecimal.tryFromUnits` and `fromRoundedUnits`, and `BeakRounding`.
- `BeakDefinitions` and `BeakModelDefinition` carry the authored behavior and
  record rules of generated models, so a generated model reads them through
  `BeakDefinitions.behaviorOf` and `rulesOf` and imports no authored code.
  Bind a set once per isolate; binding an equal set again is a no-op, a
  different one throws, and a lookup before binding throws too.
  `BeakModelRegistry.of(models, definitions:)` binds, then registers, and
  rejects a definition for a table outside the model set.
- `BeakAdmission` and `BeakTranslationSpec`: the constant facts a generator
  records on `BeakModel.admission` (writable and hidden columns, restore key,
  translation columns, write binding, the reason a model is read only).
- `BeakModelBehavior.builtInRows` refuses to delete (and with `lockEdits`, to
  edit) rows flagged as built in.
- `BeakErrorCode` is the one enum of failure categories. Each value carries
  its `wireName`, the string on the wire, and `BeakErrorCode.fromWireName`
  returns `null` for a code this version does not know. `BeakException.fromCode`
  turns a code into the matching exception, and the client and
  `BeakSaveError.toException()` both go through it, so the code-to-exception
  mapping lives in one place. `BeakSaveError.code` is a `BeakErrorCode?`, and a
  code from a newer server decodes to `null`.
- `BeakOperationReason` names why a save operation was not applied
  (`BeakOperationResult.reason`). It is serialized by name, so the wire format
  is unchanged.
- `BeakQuerySpec.copyWith`, `replacingFilter` and `replacingSearch` change one
  part of a spec and keep the rest (`withTrashed`, loads, sorts, pagination), so
  code that scopes or narrows a query no longer rebuilds it by hand.
- Typed predicates on field refs: `isIn`, `notIn`, `between`, `startsWith` and
  `endsWith`, next to the existing comparisons. `BeakFieldRef.relationPath`,
  `relationLoad` and `relationLoadWith(nested)` give the relation loads a field
  reached through relationships needs.
- `BeakChildRelationship`, the sealed parent of `BeakHasMany` and `BeakHasOne`,
  carries `foreignKey` and `owned`, so commit, candidate-graph and duplication
  code matches one type instead of two.
- `BeakConditionalWriteDataSource` (`updateIfUnchanged`, `deleteIfUnchanged`):
  an optional interface for a data source that accepts `expectedUpdatedAt`.
  A source that implements it turns `commitCapabilities.conditionalWrites` on,
  and the server no longer tests for `WormDataSource` to decide that.
  `WormDataSource` implements it.
- `BeakActiveContent` (`types`, `isActive(mimeType)`): the content types a
  browser renders as a document or runs as script, shared by the S3 driver and
  the local uploads router.
- `BeakPrincipal.fromJson` rejects a non-string role, and `BeakSession` holds a
  `BeakPrincipal`. `BeakSemantic.percentage(percentageScale:)` takes the
  scale, and `BeakSemantic.none()` is a column's default.

#### beak_backend

- **Typed policies.** `BeakPolicies`, `BeakModelRules` and `BeakAccess` (`role`,
  `authenticated`, `anyone`, `any`, `all`, `not`) are a typed rule set that
  denies everything it does not list, with row scopes, per-action rules and
  read-only fields. `readOnlyFields` are enforced on the server: a client-supplied
  value is a 422 field error on create, update, validate, attach and detach,
  upload and graph commits, and the field is left out of the writable set.
- `BeakServer` and `BeakServerDefaults.build` accept `middleware` (after
  authentication, inside the error mapping, the first listed outermost),
  `routes` (tried before the generated API; a 404 or 405 falls through to it),
  `corsOrigin`, `generateId`, `transformRunner`, `graphOnly` and `outbox`.
  `BeakServer` also takes `now`, and exposes `outbox` and `onUnexpectedError`.
  `beakApiRouter` takes `transformRunner`, `onUnexpectedError` and `graphOnly`.
- `BeakOutboxSchedule(handlers:, interval:, drainLimit:, leaseDuration:,
  retryDelay:, maxAttempts:)` and `BeakOutboxLoop`: pass `outbox:` to
  `defaults.build` and `BeakServeHost.serve()` drains the outbox while it
  listens, and stops the loop after the drain in flight when the returned server
  closes. `BeakOutboxSchedule.validate()` throws a `BeakConfigurationException`
  for an invalid interval, drain limit or retry policy.
- `BeakServeHost.serve()` applies the host migrations and runs its seeders when
  the database is in-memory (`DATABASE_URL=sqlite::memory:`).
- `package:beak_backend` (and `package:beak/server.dart`) re-exports Shelf's
  `Handler`, `Middleware`, `Pipeline`, `Request` and `Response` and shelf_router's
  `Router`, so a `lib/server.dart` needs no direct Shelf dependency.
- Transactional graph finalizers and a durable outbox with leases, bounded
  retries and stable effect keys for idempotent provider adapters.
- Typed candidate-graph relationship writes preserve staged identities and
  revision guards.
- worm: `CurrentReadCapable` supplies current locking reads for MySQL guarded
  no-op writes, avoiding repeatable-read snapshots when changed-row counts are
  zero.
- `BeakPolicy.canDeleteUpload`, a dedicated authorization hook for upload removal,
  so the file's storage key never flows through `canDelete`'s record-id parameter.
- Upload routes resolve their column first: an unknown column is a 404, a non-file
  column a 422.
- worm_sqlite refuses adding a referencing column that has a non-NULL default
  (`alter.addColumn.foreignKey`), since SQLite would make every existing row point
  at the default.
- `BeakServerDefaults.build(storage:, dataSource:, signedUrlLifetime:,
  maxPerPage:)` takes a storage driver, a data source other than the worm
  default, the lifetime of signed upload links (one hour) and the largest page
  served (200). `BeakServer` also takes `onWarning`, which receives the one line
  it prints at boot when it listens beyond loopback with the allow-all policy.
- `POST /api/commits` is mounted over every data source. Over a source that is
  not a `WormDataSource` on a transactional adapter a save is staged: every
  operation is authorized first, then written through the source's own
  `create`, `update`, `delete`, `attach` and `detach` in dependency order,
  stopping at the first that fails. There is no rollback, and the receipts live in
  memory (`maxStagedReceipts`, 1024 by default).
- `GET /api/{table}/capabilities` reports `canCreate` and `canDelete` next to the
  field lists. `BeakModelRules(hiddenFields:)` hides a field from the principals a
  `BeakAccess` names. `WormDataSource.authorizeRead` is the read check that a
  graph preparer hands to `BeakCandidateGraph.open`, so it loads only what the
  caller may read.
- `BeakOutboxTable`, `BeakFrameworkTables.outbox`, `BeakOutbox.prune`,
  `BeakGraphCommitService.pruneReceipts` and `BeakCommitReceiptTable.createdAtColumn`
  let a project map the outbox onto its own table and prune old rows and receipts.
- Receipts carry a creation time. The framework migration
  `20261205_000000_beak_commit_receipts_created_at`
  (`BeakCommitReceiptsCreatedAtMigration`) is the third one, after the receipts and the outbox. It adds a nullable
  `created_at` to `_beak_commit_receipts`, fills existing rows with the time it
  runs and is safe to run twice. `BeakCommitReceiptTable.beak.createdAtColumn` is
  `'created_at'`, and the commit service stamps it on every receipt it inserts,
  for any table that names a `createdAtColumn`.
  `BeakCommitReceiptTable.prune(adapter, olderThan:, now:)` deletes receipts older
  than a given age and returns how many it removed; a generated host calls it as
  `BeakCommitReceiptTable.beak.prune(adapter, olderThan: ...)`.
  `BeakGraphCommitService.pruneReceipts` delegates to it.
- A stored receipt leaves out the values of password columns
  (`BeakSemanticKind.password`), in the request and the result, in relations and
  in a command's input, for durable receipts, their checkpoints and staged
  receipts. The request hash still covers the full plan, so replaying a save with
  another password is a `409`.
- `BeakGraphCommitService(onUnexpectedError:)` reports what a commit catches when
  the failure is the server's own (storage, configuration, internal, or not a
  `BeakException`), and `beakApiRouter` passes its listener through.
- Graph commits no longer queue inside the process on a pooled adapter that
  declares `AdapterCapabilities.supportsConcurrentTransactions` (worm's Postgres
  and MySQL adapters do). Two saves of one request are settled by the receipt's
  primary key, as they are across processes. Every other adapter, and every data
  source that is not a `WormDataSource`, is still serialized.
- Salted password hashes. `hashBeakPassword(password, {secret, iterations})`
  returns `pbkdf2-sha256$<iterations>$<salt>$<hash>`: PBKDF2 over HMAC-SHA256
  with a random salt per call and `defaultBeakPasswordIterations` (100,000)
  rounds.
  `verifyBeakPassword` compares in constant time and answers a
  `BeakPasswordVerdict` (`invalid`, `valid`, `validNeedsRehash`). A hash from the
  earlier unsalted HMAC scheme still verifies as `validNeedsRehash`.
  `hashBeakPasswordInBackground` and login derive in an isolate, and an unknown
  user pays one derivation too. `BeakAuthSessions(onPasswordRehash:)` receives the
  account and a fresh hash after a successful sign-in with an old one, so the host
  can persist it. Nothing throttles login.
- `DATABASE_URL` honours `sslmode`: `disable`, `allow` and none connect without
  TLS, `prefer` and `require` encrypt, and `verify-ca` and `verify-full` also
  verify the certificate chain and host name (`ConnectionConfig.verifyCertificate`
  in worm). Any other value stops the boot, so a typo cannot turn TLS off.
  `BeakBackendConfig.databasePoolSize` (default 10) is read from
  `DATABASE_POOL_SIZE` (1 to 1000, anything else is a `BeakConfigurationException`
  that names it).
- A `BeakConfigurationException` reaches a client as `Server configuration
  error.` with its code, like a storage failure, and the detail goes to
  `onUnexpectedError`.
- Upload permissions. An upload is allowed when the principal may create the
  model or update a record of it. Removing an uploaded file is refused with a
  `403` when a row outside the principal's scope references its key, and a fresh
  upload nobody references can still be removed.
- Active content types (`BeakActiveContent`: HTML, SVG, XML and the JavaScript
  and ECMAScript types) are neutralised on both upload paths: the S3 driver
  stores them as `application/octet-stream` with `Content-Disposition:
  attachment` (`S3ObjectClient.putObject(contentDisposition:)`), and the local
  uploads router serves them as downloads.
- `ImageTransformRunner` decodes and transforms in an isolate, so a large image
  does not block the server's event loop, and runs at most
  `maxConcurrentTransforms` (default 2) at once.
- `BeakS3Config.operationTimeout` and `BeakFtpConfig.operationTimeout` bound each
  S3 request (120 seconds by default) and each FTP operation (30 seconds), through
  `S3StorageDriver.fromConfig`, `FtpStorageDriver.fromConfig`, `registerS3Storage`
  and `registerFtpStorage`. `BEAK_S3_OPERATION_TIMEOUT_SECONDS` and
  `BEAK_FTP_OPERATION_TIMEOUT_SECONDS` set them; a value that is not a whole
  number of at least 1 stops the boot.
- `package:beak_backend` ships an `example/` and a test that keeps
  `beakBackendVersion` equal to the pubspec's version.
- `BeakTransformRunner.inspect` reads an image's size from its header, and
  `ImageTransformRunner(maxPixelCount:)` (50 megapixels by default) refuses a
  larger bitmap before it is decoded. `BEAK_S3_PUBLIC_BASE_URL` names the
  address S3 file URLs are built from. worm_postgres exports `decodeColumnValue`.

#### beak_test

- `InMemoryBeakDataSource` follows the backend more closely: dotted relation
  paths and relation filters, has-many attach and detach, `like` patterns with
  `%` and `_` (with `\` as the escape character, through `beakLikeRegExp`), and
  search through the same filter builder the server uses (`beakSearchFilter`). A
  widget test that filters or searches now sees what the server would return.
- `runBeakDataSourceContract` has groups for relation loads and for `attach` and
  `detach`, so a custom data source is held to them too. Without `relationModels`
  it registers no relation group.
- The in-memory source keeps the type of the primary key it was given (an `int`
  stays an `int`), and the record factory takes `overrides` as a typed
  `List<BeakFieldValue>`, and picks valid values by semantic kind first (an email
  column gets an email).

#### beak_frontend: lists, filters and navigation

- Composed resource lists with query presets, grouped filters, saved views and
  shared query state for tables, operational summaries and exports. Conditional
  count and sum measures share the base filter, search and authorization scope.
  The filter drawer has a `Saved views` picker beside `Save as view`, and the
  panel registers the saved-view model itself, so it needs no resource.
- Resource filter bars default to compact chips that open their typed editor in a
  popover, with a clear action (`BeakFilterBarPresentation`).
- Configurable filter choice layouts, columns, all-value labels and advanced
  groups; typed range presets with semantic or calendar bounds, sheet width and
  descriptions. Value-bearing quick-filter chips, accessible inline date ranges,
  distinct preset count tones and per-preset row heights. Clearing an editable
  preset default stays cleared in previews, applied queries and bookmarks.
- Lists support compact quick-filter labels independently of full editor labels,
  collapsed summaries and compact summary strips, and configurable search
  placeholders. Presentation columns share their declared text alignment between
  headings and cells. Typed table columns expose `cellPadding`.
- `BeakListDefinition.scrollMode` chooses a bounded table viewport (the default)
  or intrinsic rows within page scrolling. `BeakNavigationItem.showCount`,
  `BeakListDefinition.fitTableToRows` and `floatingBulkActions` configure
  authorized navigation counts, list density and bulk actions.
- Compact composed lists scroll their overview and filters around a bounded row
  viewport, keeping pagination reachable at phone widths. Header search becomes a
  labelled icon button on compact screens, keeping the global command-search
  callback and the configured hint.
- Navigation can present the current record as a contextual branch and opt
  resource identifiers into semantic code typography, including breadcrumbs.
  Record breadcrumbs preserve the parent resource hierarchy. Navigation items can
  show authorized destination counts that refresh after writes.
- `BeakReadViewModel<T>` and `useBeakRead<T>(read, initial:, keys:, source:,
  table:)` are the one way a widget reads data: the view model holds `data`,
  `failure`, `isLoading` and `hasData` as signals, keeps the newest answer,
  keeps the previous data when a read fails and drops answers after dispose; the
  hook rebuilds on them, loads again when its `keys` or its table's revision
  change, and offers `retry` and `replace`. The blocks, the relation manager,
  the attention list, saved views, filter previews and the table capabilities all
  read through it.
- `BeakRoutes` names the panel's paths (`home`, `forbidden`, `serverError`,
  `login`, `register`, `recover`, `lock`, `maintenance`, `comingSoon`) with
  builders for the parameterised ones, so no screen spells `'/login'`.
  `BeakQueryState.uriParameter`, `encoded` and `decode` are the one codec for a
  query in a URL. `BeakNavigationItem.isVisibleTo`, `BeakQueryController.presetOf`
  and `countOf`, `BeakFilterDef.scalar(field)` and `BeakAuthConfig.resolveAdapter`
  remove repeated lookups.
- `BeakColorTheme`, an extension on `BeakColor` with `swatchOf`, `colorOf`,
  `resolve(context)` and `badge`: one mapping from a semantic colour to the
  panel's theme, used by tables, blocks, record templates and forms.

#### beak_frontend: forms, wizards and drafts

- Reusable form sections, inferred dependent pickers, resumable drafts, change
  review, conflict resolution, an inspector and owned-graph duplication.
- Typed record templates, searchable selection cards, grouped variant catalogs,
  full-screen form wizards, progress, timelines, capacity indicators and inline
  named commands over the configured-form runtime. Inline model-command argument
  forms share their owner's dirty guard, durable drafts, validation and receipt
  recovery; primary commands can consume the same arguments in one atomic
  submission.
- Form layouts can opt into draft-derived change indicators for persisted
  editable fields, inline command arguments and newly added compact rows.
- Detailed form progress can opt into an intrinsic connected timeline rail.
  Wizard rails support live completed-step descriptions using the panel's
  formatting policy and contextual footer guidance. Header draft timestamps come
  from successful local writes or explicit resumption of a saved draft.
- Wizard steps separate navigation labels from pinned content headings and
  introductions. Input scrolling and step changes preserve the managed draft.
  Declarative wizard review sections navigate through session-owned step state;
  custom components read `BeakFormReader.stepIndex` and call
  `session.goToStep`.
- Record actions declare optional resource roles, including document actions.
  Generated lists and live read and edit forms honor them without changing
  permissions. Custom form frame builders also receive the current presentation
  mode.
- Relation card inputs can match and select an eligible default through
  `defaultOptionMatch` and `selectDefaultOption`, preserving manual choices and
  guarding stale dependency responses. Relationship pickers invalidate
  independently. Exact relationship code entry with automatic scoped lookup,
  loading, validation and local Apply and Remove actions.
- Relationship tables support inline advanced forms, typed identity controls and
  explicit compact cell widths, row padding and dividers, and omit empty row
  grids. Checkbox catalogs stage priced owned extras; retired selections remain
  removable. Compact relationship rows support minimum height, a configurable
  stacking threshold, scoped identity input sizes and conditional read-only
  details.
- Advanced collection creation opens the complete row editor immediately and
  discards the staged row on cancellation.
- Form sessions coalesce identical pending queries without retaining settled
  results; mutation notifications invalidate pending joins.
- Dynamic scalar inputs declare typed presentation dependencies for automatic
  relationship loading and permission-aware rendering. Calculated values support
  read-only field and checkbox presentations with explicit loading and permission
  dependencies; input labels and workflow milestones can describe the live draft.
- Scalar radio inputs support cards with option descriptions and icons through
  `inputRadio(cards: true)` and `BeakInputOption` metadata. Typed date shortcuts
  retain a full calendar picker; text placements support multiline sizing and
  model-derived character limits and counters. Quantity inputs forward an
  optional `controlWidthInPixels`, and `inputQuantity()` has typed bounds.
- `BeakFormatting.dateInputPattern` separates editable calendar and filter
  endpoint labels from date display, inheriting `datePattern` by default and
  preserving typed values, locale and portable policy serialization.
- Live form summaries can repeat related draft rows, including nested extras,
  without a separate editor. Conditional lines, reactive labels, tax captions and
  value emphasis share the panel formatting policy. Summary labels use the
  available width beside trailing prices; summary headings and inset metric strips
  support compact themed presentations. Capacity tracks support compact,
  accessible presentations with reactive explanations.
- `BeakCatalogPresentation.rows` composes compact variant, price and quantity
  rows; bounded local facets use `BeakCatalogFilter.matches` and typed
  dependencies; `formatBeakField` exposes shared formatting for composed option
  labels. Compact catalog toolbars combine segmented categories, accessible
  filter chips, aligned row headings and quantity steppers.
- Draft uploads, stored image URL resolution, and ordered owned galleries with
  local previews, retry and recovery, and cleanup of definitely uncommitted
  uploads.
- `BeakDraftRecord.isInteractive(node)`, `canRead(binding)` and
  `canReadField(field)` are the draft's own answers to what is shown and
  readable. `BeakFormSession.catalogOptions(...)` holds the paging loop of a
  catalog picker, and `search` returns a `BeakResult`. `BeakFormSession(strings:)`
  and the optional `strings:` of `BeakInputCodec.parse`, `BeakDraftUploads`,
  `beakPickFile`, `launchBeakUri`, `BeakModelActionRunner.execute` and
  `showBeakActionInput` word their messages in the panel language. About 90
  `BeakLocalizations` keys (English and German) cover the form inspector, the
  command menu, the review dialog, the load and retry states, the import and
  bulk-edit messages, the filter chips and the link and action messages; the
  wizard heading reads "Step 1 of 2: Basics". `BeakRelationInput.defaultOptionLabel`,
  `BeakRelationCatalog.searchLabel` and `addLabel` are `String?` and resolve to
  localized text when left `null`.
- `BeakFieldExplanation.origin` is a `BeakFieldOrigin`, next to the new
  `lifecycle` and `manuallyOverridden`. `BeakDraftChange`, `BeakDraftChangeKind`,
  `BeakDraftConflict`, `BeakFieldExplanation` and `BeakFieldOrigin`, and the
  batch import and bulk-edit views, are exported.
- Every unframed form layout (page, rail wizard, unbounded column) builds one
  footer, with the action bar and the change bar; while the change bar is pinned,
  Save and Discard appear once.

#### beak_frontend: records, detail pages and layout

- Declarative record headers and printable documents with authorized persisted
  snapshots, inferred relationship loads, shared formatting and portable HTML
  delivery. Named table action columns support operational next steps.
- Detail screens support full-region tabs, configurable aside widths, separate
  read and edit layouts over one draft, compact message timelines, copyable
  record headings, and metric spacing and reactive captions. Generated form
  headers expose edit labels and emphasis, accessible compact action menus,
  explicit Back visibility and configurable outer spacing.
- The default show page is a read-mode form derived from the model, with a
  read-only tab per to-many relationship, loaded in one query.
- Record value bindings expose `textOverflow` for deliberate natural overflow of
  short titles and `badgeDot` for labelled status markers; badge icons render
  inside the semantic badge. Declared avatar tones take part in automatic
  presentation dependencies. Record metadata follows caption typography across
  tables, relationship choices and summaries and suppresses empty badges and
  orphan separators.
- Fixed block grids stack automatically when a spanned child would be narrower
  than `minChildWidthInPixels` (240 by default), using the available container
  width; zero disables the fallback. Expanded row blocks distribute space by child
  weights after actual gaps and stack when their container becomes too narrow.
- Sections expose heading typography, color and spacing. Plain form cards use an
  accessible disclosure that retains editor state and expands on validation;
  relation choice cards align their heights. Cards support optional headings,
  controlled collapse state and automatic expansion for validation errors.
  Form and wizard aside footers share their owner session and stay pinned in
  desktop and mobile summaries. Form and block card headers have an overridable
  16-pixel content gap.
- `BeakMetricBlock` compares against a prior period (`previous:`), shows the
  change as a signed percentage with a trend icon, and draws progress towards a
  goal (`target:`). It formats through the panel's display policy with `format:`
  (`BeakValueFormat.number`, `.currency` or `.percent`; `minorUnits:` and
  `scale:` display minor-unit sums as major units or rates) and appends `unit:`
  to the value and the target. It refreshes after writes to its prior period's
  table.
- Radio choice groups inherit section heading typography and selectable-card
  geometry from shared obers_ui component themes. Framed dashboards and generated
  record details no longer add a second card behind their declared surfaces.
  Navigation count styling and distributed, keyboard-accessible pagination come
  from shared obers_ui theme options in the Foodio example.

#### beak_frontend: the panel shell, overlays and blocks

- `BeakPanel(mapException:, maintenance:)`: the shorthand takes both, so a panel
  that maps host exceptions or shows a maintenance page no longer needs
  `BeakPanel(config: BeakPanelConfig(...))`. `BeakMaintenanceConfig.redirectTo`
  (a `BeakMaintenancePage`) sends every other route to `/maintenance` or
  `/coming-soon`, signed-out visitors included, and the other page stays
  reachable for a preview.
- `BeakOverlays.ask` returns a `BeakConfirmResult` (`confirmed`, `cancelled`,
  `dismissed`), so a caller can tell Cancel from Escape, and
  `BeakOverlays.sheetWithResult<T>` returns the sheet's value. A toast takes
  `duration`, `actionLabel` and `onAction`.
- `filter:` on the kanban, calendar, chat, inbox, file manager, pricing and FAQ
  blocks.
- `useBeakTableCapabilities(source, table, {recordId})` gives a custom screen
  the server's `canCreate` and `canDelete` for the account.
  `ModelBeakDataSource.onUnauthorized` reports the failure of a dead session.
- `BeakFormLayout.fromModel(surface:)`, and `inputCombobox` takes
  `descriptionBuilder`, `dependencies` and `disabledReason`.
- `architecture_guard_test.dart` in `beak_frontend` fails a `StatefulWidget`,
  `State` or `StatefulElement` subclass in the `lib/` of `beak_frontend` and
  `beak_serverpod_flutter`.
- `BeakAuthIdentity.roles` and `BeakAuthIdentity.principal` carry the roles of
  the signed-in account, and the built-in session store fills them from the
  login response. A resource checks `BeakModel.permissions` against that
  principal.
- `BeakTheme({required light, required dark, licenses})` holds the panel's two
  `OiThemeData` and the licences a look bundles, and `BeakTheme.standard()` is
  the stock obers_ui look. The panel registers the licences with Flutter's
  `LicenseRegistry` once, when it mounts, and a theme that reads its licence
  texts from assets overrides `registerLicenses()`.

#### beak_theme_gabel

- New package `beak_theme_gabel`: the official Gabel design as `GabelTheme()`,
  a `BeakTheme` with both modes preconfigured. It brings the `GabelLight` and
  `GabelDark` color tokens, the Mona Sans type ramp (with a `fieldLabel` role
  that captions and input labels share), component themes for the controls a
  panel draws, a 64 px compact sidebar, `OiFieldDisplayThemeData`, the
  `gabelNumeric*Style` amount styles and the `gabelIconSources` icon table.
  Select it with `theme: GabelTheme()`, or `theme.preset: gabel` in `beak.yaml`.
- The package bundles Mona Sans and JetBrains Mono, with their Extended cuts
  and SIL Open Font License texts, in `lib/fonts/`. Every family is named
  `packages/beak_theme_gabel/<family>`, so an app declares no fonts, and
  `GabelTheme` adds the licences to the app's licence page once.
  `package:beak_theme_gabel/testing.dart` exports `loadGabelFonts()` for
  widget tests and goldens.
- `beak` does not depend on it, so a panel that keeps the stock theme ships none
  of the fonts (about 360 KB). The Foodio example uses the package in place of
  its own copy of the theme.

### Changed

- Breaking: the form layout `BeakColumns` is `BeakRow`, named after the axis
  it lays out. It still wraps to one column when the width is too narrow.
- Breaking: the definition annotation `ServerpodModel` is
  `ServerpodAdminModel`, leaving the bridge model `ServerpodModel` as the only
  type with that name. `ServerpodAdminModel.editable()` replaces
  `ServerpodModel.editable()`.
- `@Display()` on a translations `@HasMany` reads the target's `@Display` field
  in the panel language. The generated relation carries the resolver, so a
  category picker no longer shows `createdAt` for a row whose text lives in
  `product_category_translation`.
- Breaking: `@ServerpodAdminModel(commands:)` is a `List<BeakCommand>`, not a
  `List<String>`. `BeakCommand('cancelOrder')` keeps a command without input;
  `BeakCommand('addRole', input: AccountRoleCommand)` links a `@CommandInput`
  and gives the generated handler a typed `AccountRoleCommandWrite` with
  `write.input`.
- Breaking: `BeakServerpodEngine.admitted` requires `handlers:`. It also refuses
  an aggregate that returns no write bindings while a model admits writes,
  instead of silently saving that model the stock way.
- Breaking: `BeakResource.standard(model, title)` takes `title:` as an optional
  named parameter; without it the title is the model's plural label. Its form
  card and first tab are Beak's General, not the title.
- Breaking: `runServerpodBeakAdmin(config:)` is
  `BeakPanelConfig Function(BuildContext context, BeakAuthAdapter auth)`.
- Breaking: `BeakModelAction.label` is the declared label only; the panel shows
  `model.actionLabelOf(action)`.
- `BeakTableColumn.field`, field filters and `BeakFormattedField` read their
  field's label when shown instead of copying it, so they follow the panel's
  language. `BeakGlobalAction.openList` and `BeakListDefinition.recordNoun`
  default to the model's plural label; a choice filter's `allLabel` and the
  filter sheet's record noun are Beak's own words.
- A field reached through a relationship that shows the related record's
  display column reads as the relationship (`role.displayName` reads "Role").

- **Breaking, `beak_frontend`: one theme value.** `BeakPanelConfig.theme` and
  `BeakPanel(theme:)` take a `BeakTheme` and replace the `theme` and `darkTheme`
  pair, so a panel cannot get a dark mode that is not part of its look. Wrap the
  two themes you had: `BeakTheme(light: lightTheme, dark: darkTheme)`. In a
  generated panel, `lib/theme.dart` declares one `BeakTheme beakTheme()` in
  place of `beakLightTheme()` and `beakDarkTheme()`, and `beak eject theme`
  writes it. `beak prepare` and `beak doctor` refuse a `lib/theme.dart` that
  still declares the old pair, and name the replacement.
- **Breaking, `beak_frontend`: one way to configure a resource.** `BeakResource`
  loses `label`, `section`, `detail`, `viewModes`, `createFields`, `editFields`,
  `createBuilder`, `editBuilder`, `formValueMode`, `createModel`, `editModel`,
  `editValues` and the `canXWhen` and `visibleWhen` hooks. Titles come from
  `title`, `navigationTitle` and `navigationGroup`, forms from screens, and
  visibility and permissions from `BeakModel.permissions`. `BeakScreen.label` and
  `section` become `navigationTitle` and `navigationGroup`. Every filter takes a
  typed `field:` instead of a column. `BeakPanel.fromConfig` is removed (the
  `config:` parameter stays); the form controller types are no longer exported;
  `TableViewModel` is `BeakTableViewModel`.
- **Breaking, `beak_core`: permissions are data.** `BeakPermissions` no longer
  takes a map of closures. It is `BeakPermissions(read:, write:, create:,
  update:, delete:, actions:)`, a constant `BeakAccess` per operation checked
  against a `BeakPrincipal` with `allows(operation, principal)` and
  `allowsAction(action, principal)`, so the panel and the server read one
  value. `create`, `update` and `delete` default to `write`, a command to
  `update`, and an operation with no access value is denied.
  `BeakPermissions.allowAll()` stays the default of a model. Replace
  `BeakPermissions({BeakOperation.read: () => true})` with
  `const BeakPermissions(read: BeakAccess.anyone)`.
- **Breaking, `beak_core` and `beak_backend`: `BeakAccess` and `BeakPrincipal`
  move.** They are defined in `beak_core` now. `package:beak/beak.dart` and
  `package:beak/server.dart` both export them, so an import of either keeps
  compiling.
- **Breaking, `beak_frontend`: the panel shorthand and its checks.**
  `BeakPanel.title` and `apiBaseUrl` are nullable (`Beak`, and the
  `BEAK_API_BASE_URL` define else `http://localhost:8080`). `config:` together
  with any other everyday option (`dataSource:` and `httpClient:` excepted) now
  throws a `BeakConfigurationException` when the panel builds, where the config
  used to win silently. `BeakPanelConfig` throws at boot for a navigation item
  that names no resource or page, an unknown action key in `rowActions` or
  `bulkActions`, two filters on one field, and `register: true` or
  `recover: true` without an adapter.
- **Breaking, `beak_frontend`: overlays, actions and the show page.**
  `BeakOverlays.sheet` returns `Future<void>` and has no type parameter; use
  `sheetWithResult<T>` for a value. `BeakRecordAction` roles no longer include
  `create` by default, because a create page has no saved record. The generated
  show page lists the columns visible on `BeakContext.detail`, not the form's.
- `beak_frontend`: the kanban, calendar, chat, inbox, file manager, pricing and
  FAQ blocks read up to 200 rows (`BeakPagination.maxPerPage`), say beneath
  themselves when the query matched more, and refetch after a write to their
  table. Kanban and calendar moves save as a graph commit, so a `graphOnly`
  model can be moved. A rejected commit is an `unapplied` receipt with the
  reason `rejected`, and a 404 on recovery is `unapplied` with `notReceived`,
  so the form is editable again. A 401 from any request ends the session and the
  router lands on `/login`. The idle lock is no longer held back by a form with
  unsaved edits, and it covers full-screen forms. Sign-in accepts a user name as well as an email
  ("Username or email"), and a denied action reads "Sie" in German.
- **Breaking, `beak_frontend` and `beak_core`: no string references.** Model
  actions are referenced by object (`submitAction`, `bulkModelActions`,
  `BeakActionPresentation.model`, `snapshot(onAction:)`), and server preparers ask
  `plan.runs(action)`; the action's name stays the wire id. Sorting and search
  take typed fields: `field.ascending()`, `orderBy(field)`,
  `searching(term, fields)`. Aggregates take numeric fields. Summaries are
  `model.summary(groupBy:, measures:)` read with `row.valueOf(measure)`. List
  presets, preset counts and navigation destinations (`BeakNavigationItem.screen`)
  are objects, not keys or paths. `BeakNotificationSource` takes typed fields; the
  kanban and inbox blocks take typed field references.
- **Breaking, `beak_frontend`: units in names.** Numeric size, gap and spacing
  parameters carry their unit (`...InPixels`): the form layout family and its
  input helpers, aside and page gaps, the filter sheet, table columns, record
  templates and stored images. The form layer takes model actions by object
  (`submitAction`, `BeakFormActionInput(action:)`, `BeakFormActions(actions:)`,
  `BeakFormSession.save(action:)`). `BeakSummaryBlock.groupField` is gone; the
  group label comes from the summary query's `groupBy` field.
- **Breaking, `beak_backend`: typed policy hooks.** `BeakPolicy` and
  `BeakRowPolicy` take the `BeakModel`, `BeakFieldPolicy` takes a model and a
  field ref, `BeakActionPolicy` takes a `BeakModelAction`, and the upload hooks
  take a `BeakUploadColumn`. Wire strings are resolved inside the handlers.
- **Breaking, `beak_backend`.** `initializeWormPostgres` is renamed
  `initializeBeakDatabase`. `graphOnlyTables: Set<String>` is now
  `graphOnly: List<BeakModel>` (`graphOnly: [OrderModel()]`) on `beakApiRouter`,
  `BeakServer` and `BeakServerDefaults.build`; every model listed must be
  registered. `beakApiRouter` builds its upload service from `storage:` (plus
  `transformRunner:` and `generateId:`); the `uploads:` and `validation:`
  parameters are gone. `BeakServerDefaults.dataSource` is typed `WormDataSource`.
- **Breaking, `beak_cli`.** `@Column(min:, max:, maxLength:)` are replaced by
  `rules: [BeakMin(n)]`, `[BeakMax(n)]` and `[BeakMaxLength(n)]`.
  `@BelongsTo(searchOn:)` and `@BelongsToMany(searchOn:)` take `List<Symbol>`
  (`searchOn: [#email, #lastName]`), each checked against the related schema's
  fields; a list of strings is reported with the symbol spelling to use.
  `package:beak_cli/beak_cli.dart` exports only `createBeakRunner`,
  `BeakCliEnvironment`, `BeakPortProbe` and `BeakProcessRunner`.
- **Breaking, `beak_frontend`: the metric block.** `BeakMetricBlock` renders its
  own card and no longer depends on the dashboard stat card. `format:` accepts only
  `BeakValueFormat.number`, `.currency` and `.percent`; other formats fail an
  assertion. The chart data types (`BeakChartType`, `BeakChartPoint`,
  `BeakChartMapper`, `BeakBubblePoint`, `BeakCandle`, `BeakMatrixCell` and their
  mappers) live with the blocks; imports through
  `package:beak_frontend/beak_frontend.dart` are unchanged.
- Configured forms are the single editing runtime. The older
  `BeakDataForm`/`FormViewModel` stack and the resource form-step and layout
  fallbacks are removed; page blocks remain available for read views and custom
  composition. (Breaking.)
- `beak_backend`: the host clock (`BeakServeHost(now:)`) reaches every write,
  including per-record CRUD, graph commits and upload storage keys. CORS
  allow-headers include `if-unmodified-since`, and the origin is configurable.
  `authSessions` without an `authGuard` installs
  `TokenSessionAuthGuard(authSessions.store)`, so issued tokens are validated and
  `/api/auth/me` works. `BeakServeHost.serve()` validates the outbox schedule
  before it binds the port. `BeakOutboxWorker.drain` no longer lets a malformed
  row abort the drain: it marks the row `failed` (last error `malformedRow`),
  delivers every other candidate, then throws a `BeakConfigurationException` that
  names the rows it set aside. `/readyz` probes through the model's `count()` and
  answers 503 with a generic detail; the underlying error goes to
  `onUnexpectedError`.
- `beak_cli`: the generated panel sets `title:` and `navigationGroup:` from
  `beak.yaml` `label` and `section`. `beak create` and `beak make:resource` use
  the feature-folder layout `lib/resources/<plural>/models/<snake>.dart`;
  `make:resource` also writes `lib/resources/<plural>/<snake>_resource.dart` and
  refuses to overwrite. The scaffold's `.gitignore` no longer ignores
  `pubspec.lock`; generated mode still ignores `lib/main.dart`, `bin/serve.dart`
  and `bin/migrate.dart`, authored mode only the `bin/` entrypoints. The
  scaffold's README and `AGENTS.md` match the tool: `beak dev` serves the API and
  prints the `flutter run` line, field references are `NoteModel.title`, and both
  entrypoints are explained. `beak introspect` marks the tables it reads
  `managesSchema: false` and writes column lengths as `BeakMaxLength` rules.
  `beak migrate`, `seed`, `dev` and `init` show their child process's output and
  return its exit code. `beak_cli` is version 0.9.0.
- `examples/clean_beak_config`: `ExpandShopCatalog` adds reference columns only
  through the portable Blueprint path. The receivables card's actions stack
  full-width when the card is narrower than 320 px, and the availability toggles
  are labelled "For sale" so they fit a 375 px form column. Every amount is an
  exact `BeakDecimal`, so the shop needs a fresh database (delete `beak.db`, then
  migrate and seed).
- The foodio `VERIFICATION.md` holds only reproducible commands; the design
  reference `food-ordering-shop.html` moved to `examples/foodio-adminpanel/design/`.
  The bug-report template lists the current packages. `.gitignore` anchors local
  tooling patterns to the repo root, and the examples ignore `/storage/` and
  `*.db*`.
- `tool/link_obers_ui.dart` links by declared dependencies only. A pubspec's
  `executables:` entry named `beak` used to be read as a dependency on the panel,
  which gave the pure Dart CLI an obers_ui override.
- **Breaking, `beak_core`: three more `BeakException` variants.** An exhaustive
  `switch` over the sealed `BeakException` needs arms for
  `BeakInternalException`, `BeakPayloadTooLargeException` and
  `BeakTransportException`. `BeakClient` maps the codes `internal`,
  `payload_too_large` and `transport` to them, and a response without a Beak
  code by its status (`401`, `403`, `404`, `409`, `413` and `422` to their own
  variants, any `5xx` to `BeakInternalException`, anything else to
  `BeakTransportException`). It used to report every unknown code as a
  `BeakConfigurationException`.
- **Breaking, the wire format and `like`.** A backslash in the operand of `like`
  and `ilike` is the escape character on every database (`50\%` matches the text
  `50%`), and `contains`, `startsWith`, `endsWith` and searches escape `%`, `_`
  and `\` in the term, so a term matches the text it was given.
  `BeakDateTimeValue` serializes UTC and compares by instant.
- **Breaking, `beak_backend`: the query contract.** The server serves at most 200
  rows a page; a larger `perPage` is served as 200 and the envelope's `perPage`
  says so (`maxPerPage` on `defaults.build` lowers it). A mistake in a spec is a
  `422`, not a `500`: an unknown table, field or relation, an operand of the
  wrong type, a filter nested too deep, a dotted sort, aggregate or summary
  column, a non-numeric aggregate column, bad search columns.
  `BeakPagination`, `BeakSort` and `BeakRelationLoad` decode absent optional keys
  with their defaults.
- **Breaking, `beak_backend` and `beak_storage_s3`: the server host.**
  `BeakTransformRunner` has a new abstract `inspect`. `MinioS3ObjectClient` is
  renamed `HttpS3ObjectClient` and takes `httpClient:` and `clock:` instead of
  `minio:`; a failing S3 response throws `S3ResponseException`. Storage errors
  reach an HTTP caller as a generic message, and the driver's own text goes to the
  log. Upload responses carry signed links (`signedUrlLifetime`, one hour), so a
  private bucket is readable through them. A CSV cell that would run as a formula
  starts with `'`, and a null cell is empty. `PUT` is no longer a CORS method.
  `graphOnly` no longer needs a `preparePlan`.
- **Breaking, `beak_cli`: safer commands.** `beak create` refuses a directory
  that is not empty, `beak make:migration` refuses to overwrite a file, and
  `beak introspect` stops at a schema file you edited (`--force` overrides the
  last two). `beak migrate` checks its flags per verb (`--steps` belongs to `up` and `down`,
  `--seed` to `fresh`, `--force` to `fresh` and `refresh`) and exits `64` on one
  that does not fit; `migrate fresh` and `refresh` read `WORM_ENV` from `.env`.
  `--fields decimal`
  writes a `BeakDecimal` (it wrote a `double`, which is now `--fields double`).
  With an authored `lib/main.dart` or a `panel.entrypoint`, `beak prepare` neither
  writes nor compares `lib/beak/panel.g.dart` and `app.g.dart` and removes a pair
  a generated entrypoint left behind, unless a file of yours imports one. A
  refusal reads `Cannot generate: fix these first:` and lists every issue. The
  table-name pluraliser knows irregulars (`Person` is `people`, `Day` is
  `days`). A project counts as a Serverpod admin app only when it reaches its
  server through the tunnel.
- **Breaking (development only).** The ports of the compose stack bind to
  `127.0.0.1`. The corrections table of the agent docs takes its heading from
  the version, a missing table fails `check-agent-docs`, and a removed symbol is
  proven gone against public declarations, the vendored worm packages excluded.
- **Serverpod 4.0.4.** `examples/serverpod` and the pinned CLI in
  `tool/serverpod_cli_4` move from 4.0.3 to 4.0.4, and the generated client and
  protocol are unchanged. The declared `>=4.0.3 <5.0.0` ranges stay.
- **`analyzer >=13.1.0 <15.0.0` and `dart_style ^3.1.14` in `beak_cli` and
  `beak_serverpod_generator`** (were `^8.4.0` and `^10.0.1`, and `^3.1.0`), the
  range `analysis_server_plugin ^0.3.18` resolves to. Each package reads the
  analyzer through one file (`lib/src/analyzer_syntax.dart` and
  `lib/src/analyzer_shim.dart`), so the next major changes one file. Both
  suites pass on analyzer 13.3.0 and 14.7.0.
- **Generated code is formatted for Dart 3.13 unless told otherwise.**
  `BeakEmitters.format` takes an optional `languageVersion` and
  `BeakEmitters.defaultLanguageVersion` replaces `BeakEmitters.languageVersion`
  (3.11). `generateServerpodCompanions` takes the same parameter, where it used
  the installed `dart_style`'s newest version. The examples are regenerated:
  a blank line now separates `package:` imports from relative ones.
- **Breaking, Dart `^3.12` and Flutter `>=3.44` for the panel packages.**
  `beak_frontend`, `beak`, `beak_serverpod_flutter`, `beak_theme_gabel`,
  `beak_test_flutter`, the `beak create` scaffold and the examples move from `^3.11.0` and `>=3.41.0`, because go_router 18 needs
  them. The pure-Dart packages stay at `^3.11.0`. Two constructors
  (`BeakNavigationItem.resource` and `.screen`) and `BeakTableViewModel` take their
  private fields as private named parameters, which Dart 3.12 allows.
- **`go_router ^18.1.1` and `signals ^7.1.0`** in `beak_frontend`,
  `beak_serverpod_flutter` and the examples (were `^17.3.0` and `^6.3.0`). Beak's own
  use of go_router needed no change. signals 7 deprecates `Watch`, so the panel
  builds its reactive subtrees with `SignalBuilder`.
- **`beak_image` takes `image ^4.9.2`**, where it pinned 4.9.1 exactly. image 4.9.1
  needed `xml ^7`; from 4.9.2 it does not need xml at all, so a project that keeps
  `xml ^6` for another package no longer needs an override. Tested at 4.9.2 and
  4.12.0.
- **The vendored worm tooling leaves the legacy stack.** `worm_lints` is an
  analyzer plugin on `analysis_server_plugin ^0.3.18`, named under `plugins:` in
  `analysis_options.yaml`, where it was a `custom_lint` rule whose runner crashed
  `dart analyze` at the repository root; `custom_lint` is gone from `worm`.
  `worm_generator` moves to `build ^5`, `source_gen ^4.3.1`, `build_runner ^2.17.1`
  and `analyzer ^14` (were `^2.4`, `^1.5`, `^2.4` and `^6`), and `worm_mongodb` to
  `mongo_dart ^0.10.10` (was `^0.9`).

- **Breaking, `beak_core`: one error vocabulary and typed queries.**
  `BeakClient.query(spec)`, `aggregate(spec)` and `export(spec, ...)` take the
  table from the spec instead of a `table` argument, and `BeakTableRef` and
  `BeakModel.ref` are gone. `BeakSaveError.code` is a `BeakErrorCode?` (it was
  the string `unknown` for a code the client did not know) and
  `BeakOperationResult.reason` is a `BeakOperationReason?`; both keep their wire
  strings. `BeakSemantic`'s unnamed constructor is private (use a named one, or
  `BeakSemantic.none()`), and `BeakSemantic.percentage` takes `percentageScale:`.
  `@BelongsToMany` and `BeakBelongsToMany` lose `allowCreate` and `maxAllowed`,
  which nothing read. `BeakDateTimeColumn.withFormat` is gone.
- `beak_core`: a JSON number is read as an integer only when it is finite and
  whole, so `3.7` reads as `null` where it used to read `3`. The staged commit
  source keeps its last 100 settled saves and forgets older ones, so a duplicate
  submit of a recent save is still recognised and memory stays bounded.
- **Breaking, `beak_frontend`: typed block fields.** Block configuration that took
  a `BeakColumn` takes the typed field instead: a date parameter (`startField`,
  `endField`, `timeField`, `modifiedField`) a `DateTime` field, a flag
  (`allDayField`, `featuredField`, `isMineField`, `unreadField`, `readField`,
  `isFolderField`) a `bool` field, a URL (`imageUrlField`, `urlField`,
  `posterField`, `thumbnailField`, `logoField`, `avatarField`) a `String` field, a
  size or map value (`sizeField`, `valueField`, the tile map's latitude and
  longitude) a `num` field, and titles, names, prices and totals any field. The
  invoice block's `fromFields`, `toFields`, `metaFields`, `toPartyFields` and
  `lineItemsForeignKey` take typed fields too. Drop the `.column`.
- **Breaking, `beak_frontend`: names and exports.** `BeakSessionStore` signs in
  and out with `login(email:, password:)` (a `BeakResult`) and `logout()`, the
  `BeakAuthAdapter` pair. `BeakFormLayout` and every layout node take
  `gapInPixels` (it was `spacing` or `gap`), and `BeakSection.dividerSpacingInPixels` names its divider gap.
  `BeakFormNode` and `BeakResourceScreen` are sealed, and the layout nodes
  (`BeakCard`, `BeakRow`, `BeakSection`, `BeakInput`, `BeakTab`, `BeakTabs`,
  `BeakWizardStep`, `BeakReviewSection`, `BeakRelationInput`, `BeakCalculated`)
  are final; custom form content is a `BeakFormWidget`. `BeakFormController` and
  `BeakUploadField` are no longer exported (the barrel keeps `BeakFormValueMode`,
  `BeakFilePicker` and `beakPickFile`), and the section types
  `BeakFormSection`, `BeakFormValues` and `BeakFormPredicate` are gone.
  `BeakFormSession.search` returns a `BeakResult`. `beakSearchLabel`,
  `beakSearchShortcut`, `BeakHelpButton` and `beakRelationLink` are no longer
  exported.
- `beak_frontend`: a cell, detail row or block outside a `BeakFormattingScope`
  formats with the default `BeakFormatting` policy (local time, locale format)
  instead of ISO text; the panel mounts a scope, so only widgets you place
  yourself change. The selection bar reads "3 selected" without the record noun,
  and a refused notification read shows as a label in the sheet, not a toast.
  `BeakLabels.language` is panel-wide and process-global, and `BeakLabelLanguage`
  writes it only when the language code changes.
- **Breaking, `beak_backend`: password hashes.** `hashBeakPassword` returns a
  salted `pbkdf2-sha256$...` hash, where it returned unsalted HMAC-SHA256 hex.
  Stored hashes keep verifying and are handed to `onPasswordRehash` after the next
  sign-in, so nothing breaks, but a hash you compare yourself no longer equals a
  fresh `hashBeakPassword` call.
- **Breaking, `beak_storage_s3`.** `S3ObjectClient.putObject` takes a
  `contentDisposition`, so a custom client adds the parameter (it stores the header
  with the object). `HttpS3ObjectClient` does.
- `beak_backend`: a search that names columns the principal may not read searches
  the readable ones and is refused only when none is readable, where any
  unreadable column answered `403`. A summary grouped by the primary key or a
  unique column is a `422`, since it would return one group per row. Malformed
  export `columns`, `raw`, `formats` or `formatting` answer `422` with
  `Malformed spec body: <detail>`. A to-many attach checks that its ids
  exist with one scoped `batchGet`, not a read per id.
- **Breaking, `beak_cli`: output and exit codes.** Every command writes its errors
  to stderr as one `error: ...` line (`BeakCliEnvironment.err`, which defaults to
  `out` for injected environments, and `fail(message, {hint})`) and exits `1`; an
  unreadable or unwritable file exits `74`. `beak prepare` lists each path it
  writes, and each new migration as `created    <path>`. A pubspec without a
  `name:` is refused by `prepare`, `doctor`, `init` and `make:definition`, and a
  `beak.yaml` string value must not be empty. `beak prepare` runs the Serverpod
  generation when the project has `generate:`. `beak init` writes no example by
  default (`--example` adds one, and `create` still does), and `init` and
  `create` write the same note.
  `beak doctor` reports a failed Serverpod generation as a failed check and keeps
  its `--json` output on stdout alone.
- `beak_test`: `frameworkTables` is `beakFrameworkTables`.

### Removed

- **Breaking, Serverpod admin.** The YAML inventory and the generated schema
  package: `generate.output`, `generate.inventory` and `generate.writes` are
  refused with a pointer to the definition classes, which replace them. Write
  one `@Resource` + `@ServerpodModel` class per inventory entry in the
  definitions package; each writable model has its own write binding instead
  of a shared one.
- **Breaking.** `BeakDefinitions`, `BeakModelDefinition`,
  `BeakModelRegistry.of(models, definitions:)` and `BeakPanelConfig.definitions`.
  A definition class declares `static get behavior` and
  `static get validationRules`, and its generated part forwards to them.
- **Breaking.** `BeakServerpodEngine.admitted(definitions:, writes:)`: pass
  `handlers:` (the generated `<Prefix>Handlers`). A hand-written
  `BeakWriteBindings` switch over the write enum becomes the generated
  aggregate and one handler class per model that runs custom code.

- `BeakLabels.current` and the `BeakLabels` `field`, `enumValue` and `action`
  callbacks, and `BeakPanelConfig.labels`. Labels come from the model's
  translations instead; `BeakLabels.language` is the panel's language.

- **Breaking.** `WormDataSource.softDeleteColumnKey` and
  `BeakResourceService.createdAtColumnKey` / `updatedAtColumnKey`: use
  `BeakModel.deletedAtColumnKey`, `.isDeletedColumnKey`, `.createdAtColumnKey`
  and `.updatedAtColumnKey`, which a model configures.
- **Breaking, examples.** `examples/store`, `examples/superdashboard` and
  `examples/embedded` are gone, with their CI, deployment files and tutorial
  references. `examples/quickstart` stays, byte-identical to `beak create`
  output; `examples/clean_beak_config`, `examples/foodio-adminpanel`,
  `examples/showcase` and `examples/serverpod` are the maintained ones.
- **Breaking, `beak_frontend`.** The legacy dashboard (`BeakDashboard`,
  `BeakStat`, `BeakChart` and the `dashboardStats`/`dashboardCharts` config): `/`
  redirects to `home:` or the first visible destination, and a custom overview is
  a `BeakScreen`. `BeakKpiBlock` and `BeakKpiFormat`: use `BeakMetricBlock` with
  `previous:`, `target:` and `format:`. `BeakWizardBlock` and
  `BeakBlockWizardStep`: use `BeakWizardScreen` for data wizards, or `OiWizard`
  from `package:beak/ui.dart`. `BeakMetricBlock.prefix` and `.suffix`: use
  `format:` for money and `unit:` for a unit. `beakChartWidget` is no longer
  exported. The dead `BeakDetailView`, relation fields and `ReferenceCache`.
- **Breaking, `beak_cli`.** The `lib/resources/<table>.dart`
  `BeakResource beakResource(BeakResource generated)` override: `beak prepare`
  reports the file and points at a `BeakResource` subclass, which
  `beak eject resource <table>` writes. The `lib/dashboard.dart`
  `beakDashboard()` override and `beak eject dashboard`: declare a `BeakScreen`
  with `path: '/'` under `lib/screens/`.
- **Breaking, `beak_backend`.** `GET /api/search`, `GlobalSearchService`,
  `BeakSearchHandlers`, `BeakClient.search` and `BeakSearchHit`: the panel searches
  each model through `globalSearchSources`. `BeakResourceService.query` and
  `aggregate(scope:)`. `BeakGraphCommitService(validation:)` and
  `beakApiRouter(validation:)`: custom rules belong on the model or in
  `preparePlan`. `postgresAdapterFromUrl` is private; use `adapterFromUrl` or
  `initializeBeakDatabase`. Un-exported internals: `WormQueryTranslator`,
  `WormRecordModel`, `BeakCrudHandlers`, `BeakExportHandlers`,
  `registerExportRoutes`, `BeakUploadHandlers`, `registerUploadRoutes`,
  `registerBeakCommitRoutes`, `beakResourceRouter`, `beakLocalUploadsRouter`,
  `beakHealthRouter`, `generateUuidV4`, `CsvExportService`, `UploadService`,
  `BeakResourceService`, `ValidationService` and `beakRowScope`.
- **Breaking, `beak_core`.** `BeakImageColumn.thumbnail` and `@Image(thumbnail:)`.
  Nothing read them. A rendition comes from a `BeakThumbnailTransform` in
  `transforms`.
- `beak_cli`: the unused `BeakDatabaseOpener` typedef; `isIntrospectableUrl` and
  `openPostgresConnection` are private to the live-schema reader.
- `beak_frontend`: the `StatefulWidget` behind the form error anchor, now a hook
  widget, and the list toolbar's `showSelector: false`, which hid the saved-view
  picker.
- The tracked `.flutter-plugins-dependencies` under `packages/beak_frontend`, and
  the obsolete `/SUPERDASHBOARD_STATE.md` ignore entry.
- `package:minio` and, with it, the `dependency_overrides: xml: ^7.0.1` that a
  project depending on both `beak` and `beak_storage_s3` needed. The internal
  `requireJsonMapOrNull` in `beak_core`.

### Fixed

- A restricted foreign key answers `409` and not `500`. SQLite reports an `ON
  DELETE RESTRICT` refusal with a result code the driver did not map, and
  PostgreSQL reports it as `23001`; both are now a `ForeignKeyException`, so a
  direct `DELETE` is a `409 conflict` and a delete in a graph commit is an
  `unapplied` `rejected` outcome.
- `GET /api/{table}/capabilities?id=` decoded the id twice, so an id holding a
  literal `%` answered `404` or matched another record.
- A `BeakInternalException` thrown on the server reached the client with its own
  message; the body is now the fixed `Internal server error.`, and the message
  goes to `onUnexpectedError`.
- A direct write on a `graphOnly` table answered `422` before the policy check,
  so an anonymous caller could learn which tables are graph-only; the policy
  answers first (`401`/`403`).
- `beak make:migration --from-drift` produced an unguarded alter that failed with
  `duplicate column name` on a fresh database. Every alteration is now guarded on
  the introspected schema, so the migration is re-runnable. Its belongs-to key was
  created as a varchar instead of a uuid, with no index or foreign key; it is now
  an indexed foreign key. It also imported `../models/...` for schemas under
  `lib/resources/**/models`; it now imports `../<libraryPath>`.
- `beak migrate status` exited 2 and `--pretend` printed usage.
- A project with no models had an unused `beak/ui.dart` import in `panel.g.dart`.
- `beak prepare` accepted a resource class that declares only named constructors
  and wrote a `Name()` call into `panel.g.dart` that does not compile. That class
  is now left alone and its model keeps the generated default.
- `beak eject main` dropped the project's `lib/panel.dart` override and the
  `beak.yaml` sidebar settings, listed a hidden model's resource class in the
  model's position, and wrote imports as several blocks. All three are fixed, and
  the entrypoint is `const` exactly when everything in it is constant.
- `beak create` shipped Flutter's Material counter-app `lib/main.dart`: `flutter
  create .` wrote it and `beak prepare` kept it because it had no GENERATED
  header. The scaffold now writes Beak's entrypoint before `flutter create` runs.
- Running `beak introspect` and then `beak prepare` wrote create-table migrations
  for tables that already existed.
- `@Column(maxLength:)` sized the column without validating it, while
  `rules: [BeakMaxLength]` validated without sizing it. The rule now does both.
- `beakStorageRegistry` was ignored unless `lib/server.dart` also declared
  `beakServer`. String literals generated from `beak.yaml` escape `$`.
- `beak` misuse prints the usage message and exits `64` instead of dumping a stack
  trace.
- `beak_backend`: the outbox claim ignored `availableAt` on SQL adapters; a graph
  commit's `preparePlan` ran before the policy check; integer route ids arrived as
  strings; graph commits ignored the injected clock and id generator; a malformed
  outbox row stopped every effect queued behind it on every drain; an invalid
  outbox schedule briefly bound the port and could serve requests before the boot
  failed; `sqlite::memory:` with `serve` served a database with no tables; CORS
  preflights rejected the optimistic-lock `if-unmodified-since` header, which
  broke cross-origin saves; `/readyz` leaked raw driver error text to
  unauthenticated callers.
- `beak_core`: `BeakSummaryMeasure`, `BeakSummarySpec` and `BeakSummaryRow` decode
  with typed pattern matching instead of `as` casts, wire format unchanged. Marking
  one notification read passed the notification object as the record id.
- `BeakJsonColumn`'s contract now matches its behavior: it carries its JSON
  document as text (`valueType` is `String`), with `BeakJson` used automatically
  by generated typed readers and writers over that storage.
- Eager loading: nested relation loads that share a head (`items.product` and
  `items.tax`) no longer clobber each other; the head is loaded once and every
  sibling nested relation is attached to the same records.
- Backend: malformed `POST /query` and `/aggregate` spec bodies return `422`
  instead of an opaque `500`, through a shared `readBeakSpec` helper used by the
  query, aggregate and export handlers. An explicit `null` primary key on create
  still mints a uuid, and `null` timestamp fields still stamp. CSV export runs its
  first page inside the request, so query failures map through the error boundary
  instead of streaming a `200` with a truncated body.
- Frontend: the filter bar and in-table column filters AND-merge instead of
  clobbering; `BeakDecimalColumn` cells honor their precision in the table
  (matching CSV export); a rejected many-to-many detach reverts the optimistic
  selection; concurrent table refetches resolve latest-wins; the built-in View and
  Edit row actions navigate without a wasted `getOne`; client-side content rules
  validate submitted whitespace strings exactly as the server does.
- Frontend: configured forms isolate editable semantics from transient validation
  status, keeping web input focus stable while asynchronous checks run. Combobox
  clear actions expose a separate, keyboard-accessible control, and activating the
  field opens its choices without clearing the selection. Catalog and rich search
  results disappear immediately while a changed term is debouncing. Completed and
  recovered form commands refresh related history in the current clean session;
  failed refreshes retain known relations and confirmed receipts, and hidden
  unsubmitted edits prevent replacing the draft. Record capabilities load in
  bounded batches and refresh on reload. Embedded table base filters apply from
  the first query and survive shared query changes, pagination, search and
  mutation refreshes. Stored-draft Resume and Discard actions wrap inside narrow
  forms and wizards. Picker hydration retains nested relationships requested by
  presentation bindings. Summary view switches expose their selected state, and
  chart series default to the chart palette.
- Graph commits and drafts: revision-guarded hard and soft deletion uses exact SQL
  compare-and-set checks, and unchanged graph updates preserve timestamps and
  snapshots while retaining operation receipts. Browser graph edits retain
  millisecond revision timestamps; revisions advance monotonically under a frozen
  clock, and legacy microsecond rows keep exact compare-and-set checks. Suggested
  relationship defaults preserve explicitly submitted links, and graph preparation
  reloads dependencies until values stabilize (a nonconverging calculation fails
  within a bounded number of passes). Suggested defaults do not propagate writes
  into existing snapshot records. Collection constraints inspect the final
  transaction state, including hidden siblings. Currency storage scale stays
  independent of display precision, and invalid editor text blocks saving without
  overwriting the last valid typed value.
- Uploads and media: scoped media URL lookup enforces visible record ownership,
  and cleanup handles close-during-save, recovery, preparation and partial
  rendition failures. FTP storage: `MKD` directory creation shares the transfer
  path's rooting, so relative `baseDir`s work on non-chrooted servers.
- SQLite: fresh migrations reverse registered applied migrations and reset seed
  tracking before rebuilding. A dedicated schema-reset transaction defers
  foreign-key checks until commit, retaining enforcement and rolling back failed
  populated rebuilds; unknown applied migrations fail before deletion. An alter
  that adds a column and declares a single-column foreign key over it compiles to
  one inline `ADD COLUMN ... REFERENCES ... ON DELETE ...` (it used to fail with
  `UnsupportedOperationException(alter.foreignKey)`), so `migrate:fresh` of the
  shop works again. Keys on existing columns, composite keys and dropping a key
  are still refused, with a clearer message.
- Examples: the shop's operations screen and product form no longer overflow at a
  375 px viewport, and the operations screen no longer overflows at 600 px; the
  foodio overview and orders list fit phone widths; foodio's reference theme uses
  outside card shadows without layout insets, and its provider effects advance
  monotonic revisions. Foodio saved payments require an active identity belonging
  to the customer and matching the selected payment mode, finished orders no
  longer offer approval or payment commands, seeded dish lines retain their
  allergen snapshots, queues skip obsolete charges and notifications, and paid
  financial terms cannot change without cancellation or refund.
- Tooling: `tool/check_coverage.dart` no longer describes the removed store
  example, and `test/check_examples_test.dart` expects `foodio-adminpanel`. Unlink
  no longer leaves a bare `dependency_overrides:` header behind.
- Queries: `%`, `_` and `\` in `contains`, `startsWith`, `endsWith` and search
  terms were wildcards. A `sum` or `avg` over a money column no longer goes
  through floating point: it keeps its integer units and reads back as a
  `BeakDecimal`.
- Server host: an invalid graph commit plan answered `500` at commit time and now
  answers `422`; health probes (`/healthz`, `/readyz`) failed on a bad
  `Authorization` header; a serial integer primary key could not be created or
  edited (SQLite and Postgres); a native Postgres enum column
  came back as raw bytes; a belongs-to eager load ignored its filter and a
  has-many load included a soft-deleted related row; an image that declared a
  huge bitmap was decoded before its size was checked; a port already in use
  ended in a stack trace and now in one line that names `PORT`.
- `beak_frontend`: `.formatted(currency)` on a money `BeakDecimal` threw. A
  form with no table for a relationship it adds rows to threw a bare
  `StateError` (now a `BeakConfigurationException` that names the form and the
  relationship), a `deleteOwned` table over a relationship that is not an owned
  has-many failed only when a row was removed (now when the form builds), and an
  empty `BeakTabsBlock` threw a `RangeError` (now it draws nothing, and an
  `initialIndex` past the last tab selects the last one). A refused delete shows the server's message, and a summary
  with a null capacity no longer throws. Timeline, calendar and notification
  rows without a date are left out instead of dated today. `showCounts` applies
  in every presentation, `BeakFormSections.tabs` spacing is right, and `/403`
  has a way out.
- `beak_frontend`, forms: after a stale-write refusal (`expectedUpdatedAt`) the
  form offered only to resend the same stale version, and now offers "Compare
  with latest version". `recover()` on a save that had settled replaced later
  edits with the saved value, and now does nothing unless an outcome is unknown.
  A stored enum name the model no longer has, or a non-date in a date column,
  was written back as null on an untouched save, and now stays out of the patch.
  A failed Save focuses the first invalid field, the system and browser back
  gesture asks before it leaves a dirty form, and Save waits while a stored draft
  is undecided. After a reload against a data source that keeps receipts in
  memory only, a pending save used to read as "never received" and could be saved
  twice; it now stays unknown (`receiptLost`) until the edits are discarded.
  Upload, gallery and related-table buttons have screen-reader names of their
  own, and the form's own controls follow the panel language.
- `beak_frontend`, panel: the idle lock could be left with the browser's Back
  button or a typed address, and activity inside a dialog did not reset its
  countdown. It now holds until `onUnlock` accepts and survives a failed refresh
  (a host router passes `authRefresh:` to `beakPanelRoutes` and `beakAuthRoutes`).
  A session that ended under a form with unsaved changes asked "Leave this
  form?" and left a signed-out visitor on a protected page. A record id with `/`,
  `?`, `#` or `%` built a link to another page or none. The command palette and
  the action failure toast showed the message of an infrastructure failure, and
  marking a notification read threw when the server refused it. Deleting from a
  list, saving an edit and creating a record dropped the list's search, filters,
  sort and page, and a built-in action in `recordActions` ignored permissions.
  Serverpod sign-in reported a network failure as a configuration error, and
  Enter in the registration and recovery forms did nothing. The delete toast, its
  undo button, "Back", the notification bell, the pending-actions banner and
  "Duplicate" follow the panel language.
- `beak_frontend`, data and blocks: a refused connection or a timeout left every
  list loading for ever (it is now a `BeakTransportException`), and a single
  write whose request never arrived could not be repeated (it is sent again under
  the same save identity). Two identical writes in flight were treated as one, and
  the second skipped the graph route. A dragged calendar event moved by the
  device's UTC offset, and the calendar, timeline and chat now use the panel's
  zone. Table cells opened an editor on double tap and saved a blank edit (inline
  edit is removed), a selection followed the person to the next page, and
  deleting the last row of the last page left a blank page. A refused table
  delete, related-record delete, detach or attach now says why, deleting a related
  record asks first, and a failed read shows an error line with Retry instead of
  an empty chart, board, map or "No ... yet". One unreadable saved view hid all
  the others, a page size above 200 saved earlier now loads at 200, and a kanban
  card dropped in its own column no longer writes. An export button with a field
  that is not a direct scalar fails when it builds, not when it is clicked.
- `beak_cli`: a field named like a member the generated model or its typed record
  view owns (`summary`, `record`), a non-unique `@Display`, a bare `@Image()` or
  `@FileField()` and an untyped `BeakScreen` produced generated code that did not
  compile or went unseen, and are now reported or found. `beak prepare` and `beak migrate`
  in a directory that is not a Beak project wrote files instead of refusing,
  `beak create` into a directory with files overwrote them, and `beak prepare`
  gave no note for an empty project. `beak introspect` wrote schema classes for
  `_beak_commit_receipts` and `_beak_outbox`, and warns once for each `numeric`
  column it reads as a `double`. `DATABASE_URL` from the shell now wins over
  `.env`, and `beak doctor` gives the right advice for a pending migration.
- `beak_cli` review. `beak introspect`: `--schema` was ignored on Postgres (it
  always read `public`); the foreign-key and primary-key queries joined on a
  constraint name, which is only unique within a table, so two tables that name
  a key alike were each given the other's columns; a SQLite path that did not
  exist was created as an empty database, and a database it could not read ended
  in a stack trace; a column named `firstName`, `address_line_1`, `Email`,
  `class` or `2fa` produced a class that read the wrong column or did not parse
  (it now keeps the stored name with `@Column(columnName:)` under a field name
  Dart can spell), `card_token`, `password_reset_token` and `passwordHash` were
  not taken for secrets (a word-based rule now is), a lone `created_at` was
  dropped without a word, a table without an `id` column gets a note, and
  `--out` may not leave the project. The baseline it writes is now
  `lib/migrations/adopt_existing_schema.dart`: a file name that starts with
  digits made the analyzer complain in every adopted project. `beak prepare`
  refuses a table name that is not an identifier, two schema classes on one
  table, and a field that repeats a column `timestamps: true` or
  `softDeletes: true` adds; a quote or `$` in `beak.yaml` (`api.baseUrl`,
  `server.host`) no longer breaks the generated files. `make:migration` and
  `eject panel|theme|auth|server` refuse a directory that is not a Beak project.
  `make:resource --fields` refuses a Dart keyword and the names Beak adds itself.
  A schema class named `List`, `String`, `Future`, `Function`, `Enum`,
  `DateTime`, `Schema`, `Migration`, `BeakSchema`, `Resource`, `Column` or
  `Display` shadowed what the generated code uses and did not compile:
  `beak prepare` and `make:resource` refuse it, and `beak introspect` calls the
  class of a table such as `lists` or `resources` `ListEntry` or `ResourceEntry`.
  A `sqlite:../legacy.db` URL lost its `..` (`Uri` removes dot segments), so
  `introspect`, `doctor` and `make:migration --from-drift` looked for another
  file. `beak doctor` sent a required column with no default to
  `--from-drift`, which refuses it, and the unique-column refusal blamed SQLite
  on Postgres.
  `beak eject main` refused nothing in an app that boots the panel from another
  file, and `--force` replaced the app's own `lib/main.dart`; it now refuses.
  `beak doctor` said "Beak 0.9.0 but the project resolved Beak 0.9.0" for a docs
  copy of the same version with other pages. The CLI round-trip suite skips, as
  the other service suites do, when Postgres is down.
  `beak create` refuses a name pub would refuse (`beak`, `flutter`, `class`) and
  writes `--beak-path` absolute. A file system error ends in one `error:` line
  and exit `74`. `beak doctor` named the port `0` for a Postgres URL without one.
  The singulariser took `es` off `purchases`, `licenses`, `courses` and other
  plurals of a word that ends in `se` (`Purchas`, `cours_id`); a short list of
  those words now keeps the `e`.
- Final review, authorization and writes (`beak_backend`): a row scope was not
  applied to what a write leaves behind, so a caller could create a record in
  another owner's rows, or edit one of their own into another owner's. A create
  is now judged on the record it inserts and an update on the stored row with the
  changes applied (`403`), on the per-record routes and in graph commits, and a
  scope the server cannot decide before the row exists (a relationship, a text
  match) refuses the write with a `422`. A scope with `neq` (the docs' own
  `status.neq(draft)`) used to refuse every create in a graph commit. A save the
  policy refuses as a whole stores no receipt, so anyone could fill
  `_beak_commit_receipts` with fresh `saveId`s (and, on a staged source, push real
  receipts out of the store); the same `saveId` is decided again and `recover`
  answers `404`. A rule, a unique check or a scope hit inside a write was
  reported as an unknown outcome and locked the form; it is now a rejection, as
  is a foreign key, check or data error from the commit's own SQL. A version
  precondition skipped record rules and unique checks on a source without
  transactions. Editing a record shared with other records failed for a scoped
  caller (`The record no longer exists.`), and a unique column hidden from the
  caller made every write to the model fail with `403` (per-record routes and
  commits both). Two connections racing over a rejected save ended in a `500`.
- Final review, requests and sessions (`beak_backend`): two edits of one record
  that carried the same `If-Unmodified-Since` could both succeed, so the optimistic
  lock only held for requests that arrived one after the other; a process now
  applies the edits, deletes and restores of one record one at a time.
  `POST /api/auth/login` answered `401` to a request that still carried an
  `Authorization` header from an expired session, and an account list with two
  entries for one username, or an empty secret, was accepted silently. A JSON body
  was read whole whatever its size (now at most 16 MiB, a `413` beyond it) and a
  body that was not UTF-8 answered `500` (now `422`). A request with a non-ASCII
  byte in its `x-request-id` was never answered, because the id is echoed as a
  response header; an incoming id is now reused only when it is 1 to 128 letters,
  digits and `. _ : / -`. A record key that needs percent-encoding (a space, a
  slash, a `%`, as natural keys of adopted databases have) answered `404` on get,
  update, delete, restore, attach and detach, and so did a receipt lookup for such
  a `saveId`: the router hands a segment over encoded, and the routes now decode
  it once. `batch`, `attach` and `detach` accept at most 1000 ids (`422`); a longer
  list was one `IN` statement that Postgres refuses above 65535 parameters.
- Final review, configuration and validation: `BeakEmail` used a pattern that
  needed seconds for twenty thousand dots and hours for a megabyte on the
  server's only isolate; it is now a linear check and refuses more than 254
  characters. A rejected `DATABASE_URL` and a malformed `.env` line quoted the
  password or the secret in the error the generated `bin/serve.dart` prints.
- Final review, uploads and storage: the FTP driver wrote a storage key straight
  into `STOR`, `RETR`, `DELE` and `SIZE`, and key validation let CR, LF and NUL
  through, so a crafted file name could smuggle a command; keys with control
  characters are now refused, the driver validates every key before it connects,
  and the upload service keeps only a plain `[a-z0-9]{1,16}` extension (`x.a/b`
  used to make a nested key). The local uploads router served HTML, SVG and XML
  as pages in the origin that serves the API and followed a symlink out of its
  root, and a key that needs percent-encoding answered `404`; it now sends
  `nosniff` and a sandboxing `content-security-policy`, forces those types to
  download, stays inside its root and decodes the key. A client-sent key with a
  control character, `//` or a backslash was a `500` and is a `422`. Truncated or
  corrupt PNG, JPEG, GIF and WebP data made the image decoder throw a `500`; it is
  a `422`, and an animated GIF is decoded once, for its first frame. An upload to
  a column without `maxSizeInBytes` was unbounded and buffered in memory; it is
  capped at 100 MiB. A signed S3 link
  requested for a lifetime outside 1 second to 7 days failed every request with a
  `500`; it is clamped. `BEAK_FTP_PORT=abc` became port 21 silently and now stops
  the boot, as does a port outside 1 to 65535.
- Final review, secrets and parsing: a `BeakSemantic.password` column was
  returned by every read and could be filtered on, so a `startsWith` filter read
  a stored hash one character at a time; no response carries it now and a filter,
  sort or aggregate over it is a `422` (the form is still offered the input). A
  decimal of a million digits took thirty seconds to parse on the server's only
  isolate, through a search term on a decimal column; a value with more digits
  than a coefficient holds is refused before it is converted. `POST
  /api/auth/login` compared hashes in a time that showed how many characters
  matched, and answered an unknown username faster than a wrong password; it now
  does the same work for both. A `DATABASE_URL` of `sqlite:../legacy.db` or
  `sqlite:./data/../x.db` lost its `..` segments (`Uri` removes them) and opened a
  new, empty file elsewhere, and `file:data/beak.db` became the absolute
  `/data/beak.db`; a relative path is read as written, and one with a `..` is
  resolved against the working directory.
- Final review, export and outbox: an export had no defined page order, so a row
  written mid-export could be skipped or repeated (it now tie-breaks on the
  primary key); a leading-space formula such as ` =1+1` was not escaped; a date
  pattern `intl` rejects failed after the `200` was sent and now fails up front
  as a `422`, as does one longer than 64 characters. The outbox could not run on
  Postgres: `available_at` held epoch milliseconds in a 32-bit column. It is a
  `bigint` now (a development database that already has the table needs
  `ALTER TABLE _beak_outbox ALTER COLUMN available_at TYPE bigint`), and three
  competing workers were shown to never claim one row twice. A handler that never
  answered stalled the outbox for good, and a message whose worker died was
  claimed again forever; a handler now has `leaseDuration` to answer (then the
  attempt is `timeout`), and a claim whose attempt never reported is set aside as
  `leaseExpired`.
- A path segment that is not valid percent-encoding (`%2`, `%zz`, or an escape
  whose bytes are not UTF-8, such as `%FF`) in a record key, an attach, detach or
  upload route, or a receipt lookup answers `404`, where it answered `500`.
- `InMemoryTokenSessionStore.createSession` drops expired sessions, so a server
  that logs people in for months does not keep every dead session
  (`sessionCount` reports how many it holds).
- `beak_frontend`: a bulk action ran twice on a double tap, because the bar had no
  pending guard (the row actions and the page's guards now share
  `useBeakPending`). The relation filter's option search dropped `withTrashed`, and
  so did the form's option search; both keep it now. `onOpenRelation` read the
  related record's `id`, and now resolves the primary key through the registry, so
  a model keyed `sku` opens. The relation manager reloaded after a write that
  finished once its page had been left, and touched a disposed notifier; it checks
  that it is still mounted. The profile and invoice blocks read again on every
  rebuild and did not refresh after a write; they read once per record and again
  after a confirmed write to their table. The summary block keeps its last result
  while a retry fails.
- `beak_frontend`: the model action runner, the contact-link action, the link
  opener and the action-argument dialog worded their messages in English in a
  German panel; they use the panel's strings. An address that does not parse never
  reaches the platform's link handler.
- `beak_cli`: `beak doctor`'s web-safety check read imports with a text search, so
  a double-quoted import or an `export` directive slipped past it and a doc comment
  that named the import failed it; it reads the directives. `beak introspect --out`
  accepted only a relative path; an absolute path inside the project is accepted
  now, and one that leaves it is still refused.

### Known issues

These are open at 0.9.0. None is listed as fixed above.

- **Release blocker: no `v0.9.0` tag.** A default `beak create` scaffold pins
  `ref: v0.9.0`, which does not exist until the release is tagged (use
  `--beak-path` or `--beak-ref` until then). `beak create` and `beak init`
  write `--beak-path` as a normalised absolute path and refuse a directory with
  no `packages/beak` under it (exit `64`).
- An action a composed list leaves out of `rowActions` moves to column placement
  without a warning (neither `beak_core` nor `beak_frontend` has a logger to
  warn with), so forgetting `delete` removes the row's delete button silently.
- The chat block dates a message with no time as now, because `OiChatMessage`
  needs a timestamp.
- A `BeakConfigurationException` thrown on the client before a commit is sent is
  classified as an unknown outcome, not a rejection. A receipt recovered after a
  lost response keeps the save mode `staged`.
- With a custom `auth.adapter` the panel registers no `BeakClient` and no
  `BeakSessionStore`, by design: every model then needs a data source of its own,
  or the panel a `dataSource:`.
- Hard-coded English strings remain in the panel (the list Export button, the
  semantic range control's `Custom` preset, a few block defaults such as the
  inbox's `Select a message`, the default titles of `BeakMaintenanceConfig`); they
  are not in `BeakLocalizations`. The gaps table in the theming docs lists them.
- `HttpBeakDataSource` claims durable receipts, which is true only when the
  server keeps them (a worm-backed server does). Over a server whose receipts
  live in memory, a save interrupted by a server restart reads as never received
  and can be saved twice. A `BeakConfiguredForm` whose `layout` or `steps` is a
  new instance on every build starts over each time and drops what was typed
  (panel pages memoize theirs), and a parent that builds
  `BeakPanel(resources: [...])` with new instances on every rebuild starts a new
  router and a signed-out session: keep them in a field or a `const`.
- `BeakPanelConfig.copyWith` cannot clear `maintenance` or `home` once set. The
  default session store signs the user out before it revokes the token remotely,
  so a failed revoke cannot be shown. The shop's `Product` is `@Resource()`
  without `timestamps: true`, so its bulk edits run without the `updated_at`
  conflict check.
- `OiChat` clears the typed message before
  `onSend` finishes, so a refused send leaves only the toast. `BeakClient` sets no
  request timeout of its own. An embedded `BeakDataTable` or `BeakTableBlock`
  with `enableDelete: true` shows delete to a read-only account; the server
  refuses it and the panel shows the reason.
- SQLite: `migrate:refresh` cannot roll back a belongs-to column made by a
  create-table migration (a table-level foreign key). Postgres can. The order of
  create-table migrations was proven on SQLite only.
- `BeakDecimal` cannot read an existing `NUMERIC` column, because it reads and
  writes integer units. `beak introspect` keeps `double` for such a column and
  warns; converting it takes a migration of your own. A bare `@Image()` or
  `@FileField()` is reported by `beak prepare`, because `storagePath` is required.
- A graph commit over a data source that is not a `WormDataSource` on a
  transactional adapter is staged: no rollback, receipts in memory (a restart
  forgets them), and an operation with a version precondition
  (`expectedUpdatedAt`) is refused unless the source implements
  `BeakConditionalWriteDataSource`. `canDelete` in
  `GET /api/{table}/capabilities` is approximate for a per-record policy when the
  request has no `?id=`. A principal who may write a table but not read it can
  create through a commit, but replaying or recovering that receipt answers `403`
  (a receipt needs `canView` on every table of the plan). Staged receipts share
  one bounded store across principals, and graph commits with their receipts are
  not verified on MySQL (the receipts table keeps its key and its 64 KB payload
  columns in `TEXT`).
- Beak keys a record by a column called `id`. A table whose key is called
  otherwise (`sku`, `order_id`) cannot be read or written until it has an `id`
  column; `beak introspect` notes it and goes on.
- A Serverpod client-bridge app gets the standalone or embedded `AGENTS.md`
  block, whose `beak migrate` and `beak dev` lines do not apply to it, because
  there is no bridge block yet.
- A caller who may read a model can list its soft-deleted rows with
  `"withTrashed": true`; only `restore` asks for `canUpdate`. `DELETE /api/{table}/{column}/upload` is refused
  only when a row outside the caller's scope references the key; an unsaved
  upload has no row, so the storage key is the capability. An image column checks `allowedTypes` against the declared
  type when its pipeline is empty, file columns are not sniffed for content, the
  local uploads router has no `Range` support.
- Edits of one record are ordered inside one server process. With several
  instances behind a balancer, only a graph commit's `expectedUpdatedAt` (one SQL
  statement) is an atomic version check.
- `dart test --coverage` over the whole of `beak_backend` in one process
  sometimes stalls for good after about 800 tests (the same runner stall
  `beak_cli` shows); the suite is green without `--coverage` and file by file
  with it. Run coverage per test file into one `coverage/` directory and let
  `tool/check_coverage.dart` convert it (96.6% at the time of writing).
- worm's production gate reads `WORM_ENV` from the shell, so a value in `.env`
  applies through `beak migrate` but not when `bin/migrate.dart` runs directly.
- The Serverpod admin app path is a proof, not a product: it has no uploads, no
  drift check between `.spy.yaml` files and the Beak schema classes, and no tested
  deployment. Nothing prunes `beak_commit_receipt` there, and the engine does not
  hand out the commit service, so old receipts are deleted with the generated
  model (see Limits and next steps in the Serverpod docs).
- Neither deploy image was built in the release review. Both Dockerfiles pass
  `docker build --check`, and the build commands of `deploy/Dockerfile.server`
  ran on the host.

### Migrating

Every project that already has Beak's tables runs `beak prepare` and then
`beak migrate` after the upgrade. Graph commits keep a creation time on their
receipts now, through the framework migration
`20261205_000000_beak_commit_receipts_created_at`; until it is applied, a commit
on a SQL database fails with `no such column created_at`. `beak prepare` lists the
new migration, and nothing else touches the database. The full table of changes,
with the ones that do not fail to compile, is
[Upgrading](docs/start-here/upgrading.md); this is the short version. From the
pre-0.9 line, the renames people meet first:

| Before | Now |
| --- | --- |
| `BeakPanelConfig(labels: BeakLabels(field: ..., enumValue: ...))` | Label files in `beak.yaml` `labels:`, see [Labels in every language](docs/panel/labels.md) |
| `BeakResource.standard(model, 'Products')` | `BeakResource.standard(model)`, or `title: 'Products'` |
| `runServerpodBeakAdmin(config: (auth) => ...)` | `config: (context, auth) => ...` |
| `@Column(maxLength: 80)`, `min:`, `max:` | `rules: [BeakMaxLength(80)]`, `[BeakMin(n)]`, `[BeakMax(n)]` |
| `@BelongsTo(searchOn: ['email'])` | `@BelongsTo(searchOn: [#email])` |
| `BeakResource(label:, section:)`, `BeakScreen(label:, section:)` | `title:`, `navigationTitle:`, `navigationGroup:` |
| A filter on a `BeakColumn` | A filter with `field: ProductModel.category` |
| `orderBy(column)`, `searching(term, [column])` | `orderBy(ProductModel.name)`, `searching(term, [ProductModel.name])`, `field.ascending()` |
| An action by name string | The `BeakModelAction` object |
| `graphOnlyTables: {'orders'}` | `graphOnly: [OrderModel()]` |
| `initializeWormPostgres` | `initializeBeakDatabase` |
| `BeakKpiBlock` | `BeakMetricBlock(previous:, target:, format:)` |
| `theme: light, darkTheme: dark`, `beakLightTheme()` and `beakDarkTheme()` | `theme: BeakTheme(light: light, dark: dark)`, `BeakTheme beakTheme()` |
| `BeakWizardBlock` | `BeakWizardScreen` |
| `lib/dashboard.dart` `beakDashboard()` | A `BeakScreen` with `path: '/'` under `lib/screens/` |
| `lib/resources/<table>.dart` `beakResource()` override | A `BeakResource` subclass (`beak eject resource <table>`) |
| `GET /api/search`, `BeakClient.search` | `globalSearchSources` on the resource |
| `headerGap`, `minColumnWidth`, `dividerSpacing` and the other size and gap parameters | `headerGapInPixels`, `minColumnWidthInPixels`, `dividerSpacingInPixels` |
| `MinioS3ObjectClient(minio: ...)`, `dependency_overrides: xml` | `HttpS3ObjectClient(httpClient: ...)`, no override |
| A custom `S3ObjectClient` | Add `String? contentDisposition` to `putObject` |
| `startField: EventModel.start.column` and the other block `...Field` parameters | `startField: EventModel.start`: drop `.column` |
| `BeakSessionStore.signIn(username:, password:)`, `signOut()` | `login(email:, password:)`, `logout()` |
| `spacing:` and `gap:` on the form layout nodes | `gapInPixels:` |
| `'/login'`, `'/403'` and the other panel paths as strings | `BeakRoutes.login`, `BeakRoutes.forbidden` and the rest |
| `client.query('orders', spec)` | `client.query(spec)`; `aggregate(spec)` and `export(spec, ...)` likewise |
| `BeakSemantic.percentage(scale: 100)`, `@BelongsToMany(allowCreate:, maxAllowed:)` | `percentage(percentageScale: 100)`; the two parameters are gone |
| `frameworkTables` in `beak_test` | `beakFrameworkTables` |
| A `switch` over `BeakException` | Add arms for `BeakInternalException`, `BeakPayloadTooLargeException` and `BeakTransportException` |
| `beak make:resource --fields price:decimal` (a `double`) | `price:double` for a `double`; `price:decimal` is a `BeakDecimal` now |
| `generate: {output:, inventory:, writes:}` and `definitions/resources/*.yaml` | `generate: {definitions:, handlers:}` and one `@Resource` + `@ServerpodModel` class per model, see [Generating the admin from definition classes](docs/serverpod/admin-app/generate.md) |
| `BeakModelDefinition(model, behavior:, rules:)` in a `BeakDefinitions` list | `static get behavior` and `static get validationRules` on the definition class |
| `BeakServerpodEngine.admitted(definitions:, writes: BeakWriteBindings(...))` | `admitted(handlers: ShopHandlers(order: OrderAdminHandler()))` |

#### Migrating from beak_serverpod 0.0.x

The client bridge keeps its shape: `ServerpodResource`, `ServerpodModel`,
`ServerpodCodecs`, `ServerpodQueryReader`, `ServerpodDataSource` and
`ServerpodAuthAdapter` have the constructors they had at `0.0.1`, and nothing
here asks you to regenerate with `beak_serverpod_generator`. Three things change
around them.

- **Serverpod 4.0.3 or newer within 4.x.** `beak_serverpod_flutter` used to pin
  `4.0.0-beta.0` for `serverpod_auth_core_flutter` and `serverpod_auth_idp_client`
  and now declares `>=4.0.3 <5.0.0` (and `serverpod_client` in the same range),
  so raise your own pins to match. In that line `ServerpodClientException` is
  sealed and carries only a `message`; the `statusCode` lives on
  `ServerpodClientHttpException`, and transport failures are
  `ServerpodClientNetworkException` and `ServerpodClientUnknownException`. Code
  that caught `ServerpodClientException` and read `statusCode` must catch
  `ServerpodClientHttpException` instead. `ServerpodAuthAdapter` and
  `ServerpodAuthErrors` already do, and the tunnel classifies failures with a
  `switch` over the sealed family. Serverpod 4.0.3 also raises the floors to Dart
  3.12.2 and Flutter 3.44.4 for the admin app.
- **Typed ordering and searching.** `BeakQuerySpec.orderBy` and `searching` take
  typed fields (`BeakScalarField`), not columns. Over a hand-built
  `ServerpodModel` that is
  `BeakScalarField<Object>(model: model, column: title)`, passed as
  `spec.orderBy(titleField)` and `spec.searching('term', [titleField])`. This
  matters wherever you build a spec by hand, in tests for instance.
  `ServerpodQueryReader` reads sorts and searches from those fields, and a sort
  or search on a field it does not map still throws a
  `BeakConfigurationException`.
- **The resource is configured like any other.** A bridge resource sits in a
  `BeakResource`, so `title`, `navigationTitle` and `navigationGroup` replace
  `label` and `section`, and filters take `field:`.

New, and not required: `beak_serverpod` now depends on `http` and adds
`package:beak_serverpod/wire.dart` (the tunnel), and `beak_serverpod_server`
adds the admin app path. Neither changes what a bridge panel does.
