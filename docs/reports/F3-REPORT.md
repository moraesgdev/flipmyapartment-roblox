# Phase Report — F3 / Flip My Apartment

> **Status:** source/build/automated PASS · Studio runtime **NOT RUN** (owner) · **Date:** 2026-10-26 · **Owner/agent:** Matheus / Claude · **Branch:** `feat/f3-roll-inventory` (based on `feat/f2-showroom`; PR #2 not yet merged)

## Five-line pre-implementation plan

1. Scope/files: `shared/Domain/RarityMath`, server `Domain/ProfileSchema`, `Services/{DataService, EconomyService, RollService}`, `Network/{ProtocolValidator, RateLimiter, RequestCache, StateProjection, CommandRouter, RemoteGateway}`, client `App/{ClientState, ClientNet}`, `UI/{Hud, RevealPanel, InventoryPanel, OddsPanel, Toast, Theme, Strings}`, `Controllers/RollController`.
2. Interfaces: `ROLL` plus a read-only `SYNC` (ADR-0007); acks with `requestId`, stable code, revision and summary; sanitized snapshot; injected RNG, clock and UID generator.
3. Validation: packet shape, per-command token buckets, requestId replay cache, revision check, and an atomic mutation on a deep copy (error, yield or an invariant break discards it); pity at roll 50; failures never touch pity.
4. Checks: Lune (odds, 200k-draw distribution, pity, spam, forged packets, atomicity, isolation), Rojo, StyLua, Selene, luau-lsp, CI. Studio 1- and 2-player run by the owner.
5. Risks/DoD: profiles are ephemeral until F6; Studio QA starts with 3100 coins; no auto-roll (F6); stop at the gate.

## Implemented

| Area | Behavior |
|---|---|
| `RarityMath` (shared) | Luck-weighted odds (`base × (1+0.1L)^(rank×0.5)`, normalized), pity restriction to Epic/Legendary at streak 49 with their relative weights, streak update, roll cooldown. The client uses it to display the published odds. |
| `ProfileSchema` | Schema v1 defaults (the Magnate timer is drawn from an exponential, not fixed), deep copy and every `docs/05` §3 invariant. |
| `DataService` | Ephemeral, labelled sessions; `mutate()` is the only write path: it works on a copy, rejects errors, yields and invariant breaks, and bumps the revision once. |
| `EconomyService` | Only coin writer (`debit`, `credit` capped at `maxCoins`). |
| `RollService` | Checks session, cooldown, funds and inventory cap before drawing; uniform item within the rarity; collision-checked UIDs; debit + item + pity in one mutation; cooldown starts only on success. |
| Network | Strict envelope validation; token bucket per player/command; bounded requestId cache; revision guard with a refresh snapshot; Roblox-supplied `userId` only. |
| Client | HUD (coins, pity meter, test badge), ROLL with cost, cooldown, funds and full states, neutral anticipation then a 3D reveal (rarity text + color, Epic/Legendary flash and rays), incremental inventory, odds panel, error toasts, timeout → SYNC (never a resend), responsive `UIScale` for mobile. |

## Verified: source / build / automated tests

| Check | Command | Result |
|---|---|---|
| Deterministic tests | `lune run tests/run.luau` | **PASS** `62 passed, 0 failed` (22 new F3 tests) |
| Mutation check | broke the pity reset, then the funds/pity ordering, and reran | **PASS**: 2 failures each time, green after restoring |
| Rojo build | both projects | **PASS** |
| Format / lint | `stylua --check src tests tools` / `selene src` | **PASS**: 0 errors, 0 warnings |
| Strict types | `luau-lsp analyze … src` (shared + server + client) | **PASS**: 0 diagnostics after annotating singleton-union locals (ADR-0007) |
| Builder QA | `lune run tools/inspect_furniture.luau` | **PASS** (unchanged) |

## Verified: Roblox Studio runtime

**NOT RUN.** The agent has no Studio access. Owner steps are in README "F3 roll + inventory": 1-player roll, reveal, inventory and pity; 2-player isolation; error display (spend down to 0 coins and check "Not enough coins").

## Adversarial / security review

- **Remotes:** `Remotes/Command` (client → server) and `Remotes/ServerMessage` (server → client), created only after handlers are attached.
- **Never trusted:** rarity, coins, price, item, UID or seed. A payload key outside the per-command allowlist is rejected (`{rarity="Legendary"}` and `{coins=999999}` are tested).
- **Replays and spam:** the same requestId 10× gives one debit; 10 fresh ids inside the cooldown give one roll (the rest `COOLDOWN`/`RATE_LIMIT`); stale revisions are refused.
- **Atomicity:** mutations run on a copy, and a yield or error discards everything (tested). No DataStore call happens inside a transaction (none exists before F6).
- **Isolation:** sessions are keyed by Roblox `UserId`; a requestId string reused by another player is independent; per-player limiter and cache state are cleared on leave.
- **Privacy:** snapshots contain only the documented 11 keys (tested); logs contain no user ids or profiles.

## Performance

Not measured in Studio. By construction: one Heartbeat on the client re-renders only when the visible state or the 0.1 s cooldown step changes; inventory cards are incremental; one RenderStepped runs only while the reveal is open; acks send a summary instead of the full inventory.

## Acceptance matrix (docs/07 F3 gate)

| Criterion | Status | Evidence |
|---|---|---|
| Base weights; luck reweighting | PASS | odds tests (L0 exact; normalized; monotonic) + 200k-draw distribution at L0/L5/L15 |
| Pity at 50 | PASS | scripted 49 Commons → 50th Epic; 10 seeds × 400 rolls, longest run ≤ 49 |
| Seeded tests; no client RNG authority | PASS | injected RNG; client never sends rarity/seed; forged-key tests |
| Rollback on failed debit | PASS | no-funds at streak 49 keeps coins/pity/inventory; failed mutation discards the draft |
| UID collision resistance | PASS | duplicate catalog item → distinct UIDs; collision retried; exhausted → `SERVER_ERROR`, no debit |
| Rate limits | PASS | SYNC spam limited, refills over time; ROLL spam |
| Inventory display uses server data | PASS (source) · NOT RUN (Studio) | client renders snapshot/ack only |
| 1 and 2 Studio players; clear error display | **NOT RUN** | owner |
| Fake rarity packets / repeated requests cannot issue free items | PASS | forged + replay tests |

## Known issues

| Severity | Issue | Next action |
|---|---|---|
| P1 | No Studio evidence yet (UI, remotes, 2 players) | Owner runs README F3 steps |
| P2 | Profiles are ephemeral (by design until F6) | F6 ProfileStore |
| P2 | `RemoteGateway` and the client UI have no headless tests | Studio QA; the logic they call is tested |
| P2 | No sound on the reveal (no verified asset ids) | Decide on audio assets later |
| P2 | Branch based on unmerged PR #2 | Merge #2, then retarget the F3 PR to `main` |

## Next phase (do not implement)

- F4: apartment shell and tiers, authoritative grid, placement with 90° rotation, remove/return of the same UID, collisions and local preview.
- **Explicit stop:** awaiting the owner's Studio check of F3.
