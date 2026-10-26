# ADR-0004 — String requires in shared modules and pinned Rokit toolchain

- **Status:** Accepted (pending Studio runtime confirmation)
- **Date:** 2026-10-26
- **Affected phases:** F1 onward

## Context

Shared modules (`src/shared`) must run in three places: Roblox (server and client, via Rojo), the Lune test runner (deterministic tests without Studio) and `luau-lsp analyze` (strict type checks). Instance-based requires (`require(script.Parent.X)`) only work inside Roblox, so pure modules could not be tested headlessly. Separately, the docs require pinned, verified tool versions (09-WORKFLOW §2) and no invented versions.

## Options

1. **Instance requires everywhere** — native Roblox, but Lune cannot load the modules; the domain math tests required by F3/F5/F6 would need Studio for every run.
2. **String requires (`require("./Sibling")`) in `src/shared`** — one source works in Roblox, Lune and luau-lsp. Depends on Roblox's require-by-string support.
3. **Dual modules / a require shim** — duplicates code or adds a custom loader to maintain.

## Decision

- Modules under `src/shared` require their siblings with relative string paths (`require("./GameConfig")`).
- Entry scripts (`Main.server.luau`, `Main.client.luau`) keep Instance requires through `ReplicatedStorage.Shared`.
- Toolchain pinned in `rokit.toml`: Rojo 7.7.1, StyLua 2.6.0, Selene 0.32.0, luau-lsp 1.70.1, Lune 0.11.1. The versions are the latest GitHub releases on 2026-10-26, confirmed with `--version` after install.
- Runtime config uses the seed's casing, `GameConfig.furnitureBaseValues`. `docs/01` §6 writes `FurnitureBaseValues`; the seed and the data dictionary are the more specific contract.

## Consequences

- Pure modules can be tested with Lune (`lune run tests/run.luau`) and type-checked by luau-lsp, which resolves them through `sourcemap.json`.
- **Risk:** this has not been run in Studio. If the targeted Studio build does not resolve relative string requires for Rojo-synced ModuleScripts, boot fails loudly at the first `require`. It cannot fail silently.
- `luau-lsp` 1.70.1 on Windows fails on non-ASCII working-directory paths. Run it from an ASCII path, such as a directory junction (see README).

## Rollback / reversibility

Replace the `require("./X")` calls in `src/shared` with `require(script.Parent.X)` and move the Lune tests behind a small path shim. No persisted data is affected.

## Verification / acceptance

- Lune: 25/25 tests pass (F1 report).
- luau-lsp strict analysis: 0 diagnostics. A deliberately broken probe file produced the expected type errors, so the checker resolves string requires.
- Studio: **NOT RUN**. The owner must open the built place, press Play and confirm the `[Boot] Data valid` and `[Client] Shared contracts loaded` log lines.
