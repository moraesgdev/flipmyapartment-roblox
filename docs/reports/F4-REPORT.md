# Phase Report — F4 / Flip My Apartment

> **Status:** source/build/automated PASS · Studio runtime **NOT RUN** (owner) · **Date:** 2026-10-26 · **Owner/agent:** Matheus / Claude · **Branch:** `feat/f4-placement` (stacked on `feat/blender-pipeline` → F3 → F2). Started under the owner's standing authorization to advance phases.

## Five-line plan

1. Scope: `shared/Domain/OccupancyGrid` (grid, rotated footprints, doorway, occupancy, capacity); server `Domain/ApartmentLayout`, `Services/ApartmentService`, `World/ApartmentWorld`; client `PlacementController`, `CameraController`, selectable inventory, room info in the HUD; `apartment` config block.
2. Interfaces: `PLACE {itemUid, cellX, cellZ, quarterTurns}` and `REMOVE {itemUid}` with per-field type schemas; the snapshot gains `placed` and an `apartment` view; furniture CFrames come only from the server grid.
3. Validation: ownership (NOT_OWNER), bounds and doorway (INVALID_POSITION), overlap (OCCUPIED), slots (CAP_REACHED), floor cap 65%; the UID moves inventory ↔ placed in one atomic mutation; the profile schema also rejects overlapping or out-of-room saves.
4. Checks: Lune (13 new), Rojo, StyLua, Selene, luau-lsp, mutation check. Studio by the owner.
5. Limits: no listing or sale (F5), no persistence (F6), apartment always EDITING, one plot per player (12 max per server).

## Implemented

| Area | Behavior |
|---|---|
| `OccupancyGrid` (shared, pure) | Tier rooms in 0.5-stud cells; the footprint is the nominal size plus the safety margin, rounded up, with odd turns swapping W/D; the doorway strip in front of the door is reserved and excluded from usable cells; checks for integer, bounds, doorway and overlap; occupancy ratio; capacity `min(24, 8 + 2·level)`; local center and yaw for the server-side CFrame. |
| `ApartmentService` | Plot allocation per player (freed on leave); `tryPlace` checks session, plot, EDITING state, UID in inventory, capacity, grid and floor cap before mutating; `tryRemove` returns the **same UID** (INVENTORY_FULL if there is no room). |
| `ProfileSchema` | Rejects placed items that overlap, cross the doorway or leave the room, on every mutation. |
| `ProtocolValidator` | Required typed fields per command (PLACE, REMOVE and the later-phase commands); bounded integers; empty strings refused. |
| `ApartmentWorld` | Per-plot shell (base, plank floor, doorway strip, walls with doorway and lintel, baseboards) and furniture placed from `corner + localCenter` with the quarter-turn yaw; the Legendary idle animation and the RGB cycle restart on change; the spawn sits on the porch facing the door. Teleport is skipped in the showroom place. |
| Client | Inventory cards start placement; a ghost snapped to the grid with a green/red Highlight and the reason; R/ROTATE, click/PLACE, Esc/CANCEL; select placed furniture → MOVE (REMOVE, then place again) / STORE; ROOM overhead camera with Q/E/arrows and wheel/pinch zoom; HUD `ROOM n/cap · x% FLOOR`. |

## Verified

| Check | Result |
|---|---|
| `lune run tests/run.luau` | **PASS** 82/82 (13 new F4) |
| Mutation: removed the 65% floor cap | caught (1 failure), green after restoring |
| Rojo build (both places), StyLua, Selene | **PASS** |
| luau-lsp strict (shared + server + client) | **PASS**: 0 diagnostics. It also caught a variable shadowing a function in `ApartmentService` (fixed) and a few literal-type widenings. |

## Acceptance matrix (docs/07 F4 gate)

| Criterion | Status | Evidence |
|---|---|---|
| Every footprint stays within the floor after rotation | PASS | rotated sofa flush to the wall OK, +1 cell refused |
| No overlap | PASS | OCCUPIED test; touching edges allowed; schema rejects forged overlaps |
| UID inventory ↔ placement exactly once | PASS | round-trip test; double place/remove refused |
| Server rejects collision and cross-player placement | PASS | OCCUPIED / NOT_OWNER tests |
| Floor tier geometry consistent with config | PASS | grid test per tier; world shell built from the same room |
| 90° × 4 returns the original | PASS | footprint test for all categories |
| Desktop and mobile placement tested | **NOT RUN** | owner (touch: tap to aim, on-screen PLACE/ROTATE/CANCEL) |
| Stale revision errors | PASS | inherited router guard (STALE_STATE + snapshot) |

## Known issues

| Severity | Issue | Next |
|---|---|---|
| P1 | No Studio evidence yet (shell look, ghost, camera, touch) | Owner runs the README "F4" steps |
| P2 | The ghost uses the pointer projected on the floor plane; under the room camera it is precise, but with the default camera at a low angle aiming far is harder | Use ROOM view; tune later if needed |
| P2 | RGB cycle and idle tweens run on the server per plot | Move to the client for performance in F6 hardening |
| P2 | Plots are capped at 12 per server | Match the server max players setting |

## Next phase

F5: listing, buyers (5 + the Magnate timer), affinity/occupancy quote, budgets, negotiation, atomic sale (consumes placed UIDs, credits once).
