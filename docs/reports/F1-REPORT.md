# Phase Report — F1 / Flip My Apartment

> **Status:** PASS (source/build/automated + Studio boot by owner) · **Date:** 2026-10-26 · **Owner/agent:** Matheus / Claude · **Branch/commit:** `feat/f1-foundation` @ `dc8cdb3` (+ this report)

## Five-line pre-implementation plan

1. Scope/files: `src/shared/{Types,GameConfig,FurnitureCatalog,CustomerProfiles,NetworkProtocol,DataValidator}.luau`, `src/server/Main.server.luau`, `src/client/Main.client.luau`, tool configs, `tests/run.luau`, README, ADR-0004.
2. Interfaces/dependencies: typed enums and records (furniture, customer, profile, grid, listing, offer, protocol). Catalog and customers resolve numbers from `GameConfig`. Dependency flow: Types ← GameConfig ← catalogs ← DataValidator ← Main.
3. Implementation/validation: deep-frozen config; the catalog fails loudly on a missing price; a pure validator covers the 6×5 matrix, rarity coverage, weights = 100, curves, tiers and buyers; server boot `error`s on any violation.
4. Tool tests/Studio evidence: Lune suite, Rojo build, StyLua, Selene, luau-lsp strict analysis. Studio is NOT RUN.
5. Risks/DoD: no gameplay, no art, no remotes wired. String-require runtime support still needs confirmation in Studio (ADR-0004).

## Implemented

| File | Description | Scope reason |
|---|---|---|
| `src/shared/Types.luau` | Rarity/Style/Category/Upgrade enums, 17 result codes, 10 commands, catalog/customer/profile/grid/listing/offer/protocol types | F1 contracts |
| `src/shared/GameConfig.luau` | Typed, deep-frozen transcription of `data/game-config.seed.json` | Single tuning source |
| `src/shared/FurnitureCatalog.luau` | 30 authored rows; `baseValue` resolved from config; `get`, `idsWithRarity` | Catalog |
| `src/shared/CustomerProfiles.luau` | 6 buyers; budgets/patience resolved from config | Catalog |
| `src/shared/NetworkProtocol.luau` | Remote names, command list, result codes, allowed payload keys | Protocol contract only |
| `src/shared/DataValidator.luau` | Pure validators for config, catalog and customers | F1 gate |
| `src/server/Main.server.luau` | Validates data at boot; refuses to start if invalid | Boot wiring |
| `src/client/Main.client.luau` | Proves shared modules resolve on the client | Boot wiring |
| `tests/run.luau` | 25 Lune tests: seed parity, invariants, tampered-data rejection, Rojo mapping | Deterministic checks |
| `rokit.toml`, `selene.toml`, `stylua.toml`, `.luaurc`, `.gitignore`, `.gitattributes` | Pinned toolchain and config | Tooling |
| `docs/adr/0004-…`, `README.md` | Require strategy, toolchain, run steps | Docs |

## Verified: source / build / automated tests

| Check | Exact command | Actual result | Evidence |
|---|---|---|---|
| Tool versions | `rojo --version` etc. | Rojo 7.7.1, stylua 2.6.0, selene 0.32.0, luau-lsp 1.70.1, lune 0.11.1 | session output |
| Deterministic tests | `lune run tests/run.luau` | **PASS** — `25 passed, 0 failed` | session output |
| Rojo build | `rojo build default.project.json -o build/FlipMyApartment.rbxlx` | **PASS** — `Built project to FlipMyApartment.rbxlx` | `build/` (git-ignored) |
| Sourcemap | `rojo sourcemap default.project.json -o sourcemap.json` | **PASS** | `sourcemap.json` |
| Format | `stylua --check src tests` | **PASS** (after `stylua src tests`) | session output |
| Lint | `selene src` | **PASS** — 0 errors, 0 warnings | session output |
| Strict types | `luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json --definitions=@roblox=.tooling/globalTypes.d.luau src` (ASCII junction) | **PASS** — 0 diagnostics. A deliberately broken probe file produced the expected `TypeError`s, so the checker is resolving modules | session output |
| Python spec validator | `python tools/validate_spec.py` | **NOT RUN** — Python 3 is not installed (only the Windows Store alias). Its checks are ported into the Lune suite | — |

## Verified: Roblox Studio runtime

- **PASS (run by owner, 2026-10-26 18:26).** Roblox Studio, local Play, 1 client, desktop. The agent has no Studio access; evidence is owner screenshots of the Developer Console (F9). Saved as `docs/reports/F1/studio-boot-client-console.png` and `studio-boot-server-console.png`.
- Steps: open `build/FlipMyApartment.rbxlx` (built at `248b552`) → Play → F9 → Log. Server: `[Boot] Data valid: config v1, 30 furniture, 6 customers`. Client: `[Client] Shared contracts loaded: 30 furniture, 6 customers`. Error and warning counters: 0. The player spawns on the dev baseplate (an earlier build without ground caused an endless respawn loop; fixed in `248b552`).

## Adversarial / security review

- No remotes created in F1. `NetworkProtocol` only defines names and allowed payload keys. Validation and dispatch are F3.
- The data layer rejects NaN/±inf, fractional prices, weights ≠ 100, duplicate IDs/pairs, empty rarities, orphan keys, a second rare buyer, inverted budgets and a committed showroom flag. Each case has a test.
- Runtime config and catalog rows are frozen. A test confirms that mutating them errors.

## Performance / visual audit

- N/A in F1 (no models). Owner visual decision: N/A until F2.

## Acceptance matrix

| Criterion | Expected | Status | Evidence |
|---|---|---|---|
| F1-01 Rojo mapping | shared/server/client mapped to documented services | PASS | Rojo build + mapping test |
| F1-02 30 catalog IDs | exactly 30 unique | PASS | test "30 unique ids…" |
| F1-03 Style/category pairs | 30 unique, full 6×5 | PASS | same + validator |
| F1-04 Six customers | unique IDs/styles, only the Magnate rare | PASS | customers test |
| F1-05 Rarities | all five populated | PASS | rarity test |
| F1-06 Probabilities | sum 100; luck reference curve normalizes | PASS | rarity tests |
| F1-07 Config-only tuning | catalog/customers carry no numbers; parity with seed | PASS | seed parity + resolve tests |
| F1-08 Luau type/lint | no errors | PASS | luau-lsp + selene |
| F1-09 No later-phase gameplay | no roll/placement/offer code | PASS | file inventory |
| F1-10 Studio boot | log lines on Play | PASS | owner F9 console screenshots, 0 errors |
| F1-11 Spec validator (Python) | 37 checks | NOT RUN | Python missing; ported to Lune |

## Known issues

| Severity | Evidence | Impact | Fix/workaround |
|---|---|---|---|
| P2 | luau-lsp fails on non-ASCII paths | Type check needs an ASCII path | Directory junction; documented in README |
| P2 | `placement.maxOccupancyRatio` duplicates `occupancy.maxRatio` in the seed | Drift risk | Validator enforces equality; consolidate in a later config revision |
| P2 | docs/01 writes `FurnitureBaseValues`; seed writes `furnitureBaseValues` | Naming inconsistency | Seed casing adopted (ADR-0004) |

## Next phase (do not implement)

- F2: 30 distinct procedural builders, primitives, rarity treatments, part-budget inspection, Studio-only showroom (6×5). Requires owner Studio screenshots and **explicit visual approval**.
- **Explicit stop:** awaiting owner review of F1 (and the Studio boot check) before F2.
