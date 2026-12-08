# Changelog

All notable changes to this package are documented in the
[root changelog](https://github.com/SimonErich/beak/blob/main/CHANGELOG.md). The
`beak_*` packages are versioned in lockstep, so one entry there covers all of
them.

## 0.9.0 - Unreleased

The `beak` command: `create`, `init`, `prepare`, `generate`, `dev`,
`introspect`, `eject`, `docs`, `agents`, `migrate`, `seed`, `make:resource`,
`make:definition`, `make:migration` and `doctor`.

New in 0.9.0: `init`, `agents`, `docs`, `migrate`, `seed`, `generate` and
`make:definition` for a Serverpod admin app, `eject main` and `eject resource`,
`introspect --ownership`, `create --authored`, `--[no-]example`, `--[no-]pub`
and `--skills`, `beak --version`, and a real `beak` executable.

A failing command writes one `error: ...` line, and a hint under it, to stderr,
and every other line to stdout. `beak prepare` lists each file it wrote.
`beak migrate up` and `beak migrate down` both take `--steps N`.

Beak is pre-1.0: the API is not frozen, the wire format is. See
[Upgrading](https://simonerich.github.io/beak/start-here/upgrading/) for how to
move between versions.
