# Contributing to Beak

Thanks for your interest in Beak! This guide gets you from a fresh clone to a
green gate, and explains the rules a change must satisfy to be merged.

By participating you agree to abide by our [Code of Conduct](CODE_OF_CONDUCT.md).

Coding agents: [AGENTS.md](AGENTS.md) is the short version of these rules, plus the commands that regenerate what the repository commits.

## Prerequisites

- **Dart** `^3.12` and **Flutter** 3.44 or newer (stable channel).
- **Docker** + Docker Compose (for the Postgres + MinIO integration/E2E tests).
- **Melos `6.3.3`** — pinned. Install exactly this version:
  ```bash
  dart pub global activate melos 6.3.3
  ```
  > ⚠️ Do **not** use Melos `7+`. The 7.x line moved its configuration out of
  > `melos.yaml` and into `pubspec.yaml`; this repo is on the `melos.yaml`-based
  > `6.3.3` line and will not bootstrap under 7.

## Repository layout

Beak is a Melos monorepo:

- `packages/beak` and `packages/beak_*` — the framework: the `beak` umbrella an
  app depends on, core, backend, frontend, CLI, the test kits (`beak_test`,
  `beak_test_flutter`), image, the storage drivers, the Gabel theme and the four
  Serverpod packages. The [package table in the README](README.md#packages) says
  what each one is.
- `examples/*` — the demo projects (models, server, Flutter panel) and the E2E
  acceptance suites: `quickstart`, `clean_beak_config` (the worked example the
  tutorial builds), `foodio-adminpanel`, `showcase`, and `serverpod`, a
  Serverpod 4 workspace outside the Melos scope with two CI jobs of its own.
- `packages/worm*` — the **vendored** worm ORM and its drivers. These are
  consumed as path dependencies and are *not* in the Melos scope, so
  `melos run analyze` and `melos run test` skip them. They are still edited
  here when Beak needs a change (the schema compilers, the adapter contract):
  keep such a change small, say in the PR why Beak needed it, and run
  `melos run test-worm`, which CI runs too.

`beak`, `beak_frontend`, `beak_theme_gabel` and `beak_test_flutter` reference
**`obers_ui`** by pinned git commit, so `melos bootstrap` fetches it and a plain
clone of this repo is all you need. If your change spans both repositories,
clone obers_ui beside this one and run `melos run link-obers-ui` to swap the pin
for your working copy, and `melos run unlink-obers-ui` to switch back. Unlink
before you commit: linked example lockfiles record a path into your sibling
checkout. (Melos 6.3.3 appends `-- --unlink` to the end of the whole script, so
`link-obers-ui -- --unlink` cannot unlink.)

## Setup

```bash
# 1. From the repo root — nothing else needs checking out first:
melos bootstrap                      # resolve every package

# 2. Local services (Postgres + MinIO) — waits for health, inits the bucket:
melos run up

# 3. Optional, for a Beak server you run against those services. It reads
#    .env from its working directory, so copy the settings there:
cp .env.example path/to/server/.env
```

Local dev ports are remapped so they don't collide with default installs
(configurable via `BEAK_*_PORT` env vars, see `docker-compose.yml`) and are
published on `127.0.0.1` only, because the credentials are throwaways:

| Service            | Host port | Notes                          |
| ------------------ | --------- | ------------------------------ |
| Postgres           | `25432`   | `postgres://beak:beak@…/beak`  |
| MinIO (S3 API)     | `29000`   | bucket `beak-uploads`          |
| MinIO console      | `29001`   | `beak` / `beaksecret`          |
| pgweb              | `28081`   | database browser               |

`melos run down` stops the services and drops their volumes.

## The gate (Definition of Done)

Every change must keep all six green, run from the repo root:

```bash
melos run analyze        # 0 issues, plus the repo guards and docs checks
melos run format-check   # dart format --set-exit-if-changed, clean
melos run test           # all package tests, no skips
melos run coverage       # per-package line-coverage thresholds
melos run test-e2e       # the service-backed suites (needs `melos run up`)
melos run test-worm      # the vendored worm packages, which melos ignores
```

> **Coverage gotcha:** `melos run coverage` reads existing `lcov.info` files and
> does not regenerate them. If you changed code, delete stale reports first so
> the gate sees fresh numbers:
> ```bash
> rm -rf packages/*/coverage examples/*/coverage
> melos run test && melos run coverage
> ```

Integration/E2E tests that need Postgres or MinIO are health-check-guarded: they
skip cleanly when the services aren't up, so `melos run test` passes without
Docker. Run `melos run up` before relying on them.

## Code guardrails

These are enforced by review (and partly by lints/`melos run analyze`):

- **UI is `obers_ui` only.** No `package:flutter/material.dart` or
  `.../cupertino.dart` imports (the `guard-material` check fails the build).
  Widgets are `HookWidget`; `StatefulWidget` and `State` are forbidden (the
  `guard-hooks` check fails the build). State = Signals, DI = GetIt,
  routing = go_router.
- **No type escape hatches.** No `dynamic` (except documented `// interop:`),
  no `as` casts (pattern-match instead), no `Map<String, dynamic>` as a domain
  or public API type. Prefer enums/sealed classes over stringly-typed values.
  Every public member has a doc comment (`public_member_api_docs` is on).
- **Layering.** Backend: `Handler → Service → DataSource` (the handler is the
  catch boundary that maps typed exceptions to HTTP). Frontend:
  `Widget → ViewModel → Repository → DataSource` (ViewModels expose
  `ReadonlySignal` and never `try/catch`; the Repository is the catch boundary).
- **Source-agnostic data.** `BeakDataSource` is the seam. worm types stay in
  `beak_backend`, `beak_cli` and `package:beak/migrations.dart` (a migration is
  written against worm's `Migration` and `Schema`); obers_ui types stay in the
  frontend and the umbrella UI libraries.
- **Tests verify behavior**, prefer fakes over mocks, and every bug fix ships a
  regression test.

See the [architecture docs](docs/architecture/index.md) for the full
rationale.

## Commits & pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org/): e.g.
  `feat(beak_core): add typed column system`,
  `fix(beak_backend): map malformed spec bodies to 422`.
- Keep PRs focused; describe the change and how you verified it. New behavior
  needs tests; changed behavior needs updated tests.
- Ensure the full gate is green locally before opening the PR. CI
  (`.github/workflows/ci.yaml`) runs the same six commands, and adds release
  web builds of every Beak-only example, an install smoke test (install the CLI
  from source, `beak create`, `beak prepare`) and the two jobs that gate the
  Serverpod workspace in `examples/serverpod`. A change to the docs also runs
  `.github/workflows/docs.yml`, which builds the site with `mkdocs build
  --strict`.

We recommend protecting `main` with required status checks (analyze, format,
test, coverage) and a linear history.
