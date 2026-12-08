# Changelog

All notable changes to this package are documented in the
[root changelog](https://github.com/SimonErich/beak/blob/main/CHANGELOG.md). The
`beak_*` packages are versioned in lockstep, so one entry there covers all of
them.

## 0.9.0 - Unreleased

Runs Beak's admin API inside a Serverpod 4 server, behind one gated endpoint, on Serverpod's own database.

New in 0.9.0: the whole package.

Removed before release: `BeakServerpod.uuidOf`. Read `.uuid` of the `UuidValue`, or `BeakServerpodValues.uuid(id).uuid` for a value that may be its text.

Beak is pre-1.0: the API is not frozen, the wire format is. See
[Upgrading](https://simonerich.github.io/beak/start-here/upgrading/) for how to
move between versions.
