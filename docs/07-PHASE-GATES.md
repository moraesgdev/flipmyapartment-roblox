# 07 — Phased Delivery Plan and Definition of Done

## 1. Governing rules

The MVP is delivered in **exactly six phases**. A phase is complete only if its tests and evidence criteria pass; code written ≠ feature verified. The agent **must stop** after every phase, hand over the result, and await explicit authorization to continue. F2 additionally needs owner **visual approval** of all 30 showroom models before F3. New features are prohibited without a scope change and written approval.

At the start of every phase, print **exactly five numbered lines**: scope/files; interfaces; implementation/validation; checks/evidence; risks/acceptance. Use `templates/PHASE_REPORT.md` at the end.

**Status enum:** PASS (evidence present), FAIL (reproducible defect), NOT RUN (verification never executed), BLOCKED (external dependency). Do not convert NOT RUN into PASS with assumptions.

## F1 — Foundation, Rojo, Config, Catalogs

**Deliver:**

- Valid Rojo project layout; `src/shared`, `src/server`, `src/client` where declared; startup module wiring without gameplay.
- `GameConfig.luau` typed and validated; catalog IDs and base values resolved from GameConfig; `CustomerProfiles.luau` with numeric budgets/patience resolved from GameConfig.
- `Types.luau` for furniture, customer, player profile, grid, rarity and server/client protocol contracts; strict code conventions.
- Source-level validation tooling and deterministic data checks; exactly 30 builders **registered by ID** later (do not build their real art here).
- Updated README with actual install/build/run steps **executed or clearly marked NOT RUN**.

**PASS gate:** valid Rojo mapping; exactly 30 unique catalog IDs and 30 unique style/category pairs; six unique customer styles/IDs; all five rarities represented; baseline probabilities sum to 100; config-only tuning; no Luau type/lint errors where the toolchain is available. No unauthorized later-phase gameplay. **Stop.**

## F2 — Procedural Furniture Factory and Visual Showroom

**Deliver:** 30 separately distinguishable geometry builders; shared primitives; palette/material rules; rarity visual treatments; correct pivots and bounds; showroom generator six rows × five columns; Studio-only safeguard; automatic model inspection.

**PASS gate:** 30/30 models built with labels, correct ID/PrimaryPart/base pivot, category footprint, <=40/45/55/65/80 parts by rarity; no errors/leaks; screenshots of all 30 in one view plus six style-row captures from **real Studio**. The user must explicitly approve the actual look. **STOP unconditionally before F3.**

**No fake workaround:** generated reference art or AI concept renders are not proof of runtime builder output. A builder registry containing 30 names with five duplicated geometries fails.

## F3 — Server RNG, Inventory, Reveal UI

**Deliver:** `RollService`, single-command debit/issue, unique UID, pity, cooldown, inventory cap, auto grant safety, inventory UI and rarity animation. May use **ephemeral test data** at this stage. Auto-roll upgrade not required until F6.

**PASS gate:** base weights, luck reweighting, pity at 50, seeded tests; no-client RNG authority; rollback on failed debit; UID collision resistance; rate limits; inventory display uses server data; 1 and 2 Studio player run and clear error display. Fake rarity packets or repeated requests cannot issue free items. **Stop.**

## F4 — Grid Placement and Apartment Shell

**Deliver:** authoritative apartment grid with walls/blocked entrance, player ownership, local preview, rotate 90°, removal/storage, stale revision errors and room camera; `ApartmentService` safe state transitions; one apartment per user.

**PASS gate:** every part of furniture stays within allowed floor footprint after rotation; no overlap; UID moves inventory ↔ placement exactly once; server rejects collision and cross-player placement; floor tier geometry consistent with configuration; desktop and mobile placement tested. 90°×4 returns original orientation. **Stop.**

## F5 — Customers, Quotes and Negotiation

**Deliver:** five ordinary buyer profiles + one timed Magnate, listing state, affinity and occupancy price, budgets, countdowns, negotiation, atomic sale consumption and receipt; offer/buyer UI.

**PASS gate:** golden formula tests for affinity/occupancy/budget/Magnate; buyer time stochastic and independent of listing click count; no duplicate settlement; decline/expiry/patience behavior; empty apartment cannot list; sale removes placed UIDs once and credits coins once. Fake client prices refused; latency/disconnect tests run where feasible. **Stop.**

## F6 — Upgrades, Real Persistence, Economic Simulation

**Deliver:** Luck, RollSpeed, AutoRoll, PlacementSlots and apartment tier upgrade purchases; ProfileStore schema v1 with session locking and safe lifecycle; persisted pity, inventory, placed set, upgrades, coins and Magnate countdown; one-hour seeded economy simulator and report.

**PASS gate:** all upgrades caps and prices; auto-roll honors funds/limits; data load/save and 2-server session lock QA, no partial transactions; test in Studio with Mock and separate test experience for real DataStore integration; 60-minute trace plus multiple random seeds, coin curve, acquisition times, observed rarity frequencies and Magnate intervals; test report with caveats. Only after F6 can a deployment candidate be discussed. **Stop.**

## 2. Cross-phase acceptance matrix

| Requirement | F1 | F2 | F3 | F4 | F5 | F6 |
|---|:---:|:---:|:---:|:---:|:---:|:---:|
| Config/catalog/customer source | **X** | verify | verify | verify | verify | verify |
| 30 unique procedural builder outputs |  | **X** | verify | verify | verify | verify |
| RNG, luck, pity | contract |  | **X** |  | verify | simulate |
| Inventory + unique UIDs | contract |  | **X** | **X** | verify | persist |
| Placement, rotation, grid | contract | visual |  | **X** | verify | persist |
| Style-driven pricing and negotiation | contract |  |  |  | **X** | simulate |
| Magnate time model | contract |  |  |  | **X** | persist |
| Upgrades | config |  |  | tier template |  | **X** |
| ProfileStore session locking | schema |  | mock | mock | mock | **X** |
| Studio/user visual QA | setup | **X** | **X** | **X** | **X** | **X** |
| 60-minute balance simulation | schema |  | RNG tests |  | math tests | **X** |

## 3. Handoff contract

At each gate, the engineer submits a self-contained report that allows another person to reproduce results without interpreting hidden reasoning. Include: changed file list, exact commands, error log excerpts, environment, screenshots when available, PASS/FAIL/NOT RUN for each criterion, major tradeoffs and a known-issues list classified P0/P1/P2.

- **P0:** exploit, duplication, data corruption, no ability to join or complete core loop. Block next gate.
- **P1:** material gameplay or visual failure affecting many users; block sign-off for affected phase.
- **P2:** limited cosmetic/usability issues with safe workaround; may document but require owner decision.

If tests cannot be performed due to unavailable Studio, report NOT RUN and request manual visual/runtime verification **without claiming completion**. No surprise F7 and no feature creep.
