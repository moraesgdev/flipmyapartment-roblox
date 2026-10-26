# ADR-003 — ProfileStore Session Ownership and Save Policy

- **Status:** Accepted for MVP design; pin package version at F6
- **Date:** 2026-10-26
- **Scope:** F6

## Context

Roblox persistence is vulnerable to slow writes, transient outages and simultaneous server sessions. An implementation without session locking can overwrite newer player data, enabling item duplication or loss. Manual saves after every action are wasteful and increase failure exposure.

## Decision

Use maintained ProfileStore as preferred player-data adapter, with documented active-session lifecycle and internal autosaving. Do not layer a second autosave scheduler on top. Stop all economic operations when session ownership ends, release on player leave/shutdown, and use Mock for Studio development. Use an independent staging experience for real multi-server API checks.

## Alternatives

ProfileService (older predecessor) or custom session-lock implementation were considered but have higher maintenance or migration costs. Replace only if implementation-time verification exposes a genuine incompatibility; document the change in a new ADR.

## Consequences

F1–F5 smoke tests use ephemeral fake profiles. Public publishing is blocked until F6 durable integration and failure tests pass. ProfileStore's auto-save interval can lose a small number of most recent actions on an abrupt crash; the full profile snapshot must remain coherent rather than half-applied.

## Verification

DAT-01..03, two-server reconnect, session loss, outage, and isolation of development and production data keys.
