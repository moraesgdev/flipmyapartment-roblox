# ADR-001 — Rojo, Strict Luau and Server-Authoritative State

- **Status:** Accepted for MVP design
- **Date:** 2026-10-26
- **Scope:** F1–F6

## Context

Roblox clients are untrusted execution environments. Money, inventory, RNG, offers and physics placement can be forged if the server trusts client assertions. Development also needs source control, deterministic tests, reproducible review and a clear boundary between server, client and common rendering code.

## Considered options

1. Client-side tycoon logic: fast prototyping, unacceptable trust model.
2. Ad hoc Roblox Studio-only scripts: difficult to diff, review and test as a repository.
3. **Rojo v7 + strict Luau + server-authoritative services:** chosen.

## Decision

Use `src/server`, `src/client`, `src/shared` mapped through Rojo. All economic and state transitions occur on the server. Clients may use cosmetic shared Builders for previews, but cannot change authoritative data. Every client command passes through an explicit validation gateway with bounded and idempotent semantics.

## Consequences

More up-front interface and test work, better exploit resistance and debuggability. A Rojo build alone cannot certify Roblox Studio runtime behavior; maintain separate evidence levels. No unreviewed gameplay logic is allowed in LocalScripts.

## Verification

F1 project mapping/static; F3 forged roll; F4 placement ownership; F5 double-sale; F6 persistence and end-to-end QA.
