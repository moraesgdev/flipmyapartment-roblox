# ADR-0012: ProfileRepository boundary and vendored ProfileStore

- Status: Accepted
- Date: 2026-10-27
- Phase: F6 (implements ADR-0003)

## Context

ADR-0003 chose ProfileStore with a pinned version and Mock for Studio. F6
had to wire it in without making the services untestable in Lune (no
DataStore there) and without trusting saved data blindly.

## Decision

1. **Boundary.** `Persistence/ProfileRepository` exposes `open(userId) ->
   ProfileHandle?` with `data`, `durable`, `isActive`, `write`, `release`
   and `onSessionEnd`. `DataService` depends only on it. A `memory()`
   implementation (session-locked, non-durable) backs tests and is the
   default; `profileStore(store, durable)` wraps ProfileStore.
2. **Vendoring.** ProfileStore 1.0.3 is copied verbatim to `vendor/` at
   commit `45c9847` (Apache-2.0) and mapped to
   `ServerScriptService.Packages`. CI does not format, lint or type-check
   it. There is no Wally in this toolchain; a single pinned file is simpler.
   The file was read before it was added: it makes no network calls besides
   DataStore.
3. **Studio uses `.Mock`** always, even with API access on, so playtests
   never write live profiles. Mock profiles are labelled ephemeral in the
   HUD. Published servers use the real store and are durable.
4. **Commit path.** Every successful `mutate` writes the committed snapshot
   with `handle.write` (assigns `profile.Data`; ProfileStore reads it on
   each autosave). There is no second autosave loop.
5. **Lock loss.** `onSessionEnd` closes the session, so all writes return
   `PROFILE_NOT_READY`, and the player is kicked with a rejoin message.
6. **Migration.** Saved tables go through `ProfileSchema.migrate`, a
   version-ordered step table. Newer-version, unknown-version, malformed or
   invalid profiles are refused and released untouched; they are never
   overwritten with defaults.

## Alternatives

- Wally + package index: an extra tool for one dependency.
- Calling DataStore directly: re-implements session locking (ADR-0003).
- Mock only when API access is off: Studio sessions with API on would write
  live keys.

## Consequences

- The real DataStore path (autosave timing, two-server steal, outages) is
  only verifiable on a published place; staging QA is required before
  public launch.
- Any schema change must add a migration step plus a fixture test.
