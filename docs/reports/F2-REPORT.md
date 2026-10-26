# Phase Report — F2 / Flip My Apartment

> **Status:** source/build/automated PASS · Studio runtime **NOT RUN** · **Visual gate: PENDING owner approval** · **Date:** 2026-10-26 · **Owner/agent:** Matheus / Claude · **Branch/commit:** `feat/f2-showroom` @ `554658a` (+ this report)

## Five-line pre-implementation plan

1. Scope/files: `src/shared/Visual/{Primitives,FurnitureFactory,ModelInspector,ShowroomGenerator,RarityVfx}.luau`, six `Builders/<Style>.luau` (30 dedicated functions), `src/server/ShowroomPreview.server.luau`, `showroom.project.json`, Lune tests, new visual config fields.
2. Interfaces: `FurnitureFactory.build(catalogId, options) -> Model` (Root PrimaryPart, pivot at the floor-contact center); `ModelInspector.inspect(model, definition) -> Report`; `ShowroomGenerator.generate(parent, options)`.
3. Validation: rarity part budgets, pivot, floor contact, bounds within config tolerance, allowed materials, Neon only Epic+ (≤2), Legendary effect caps, one isolated idle part, unique geometry signatures.
4. Checks: Lune build of 30 models + 100-build stress, `showroom-inspection.txt`, Rojo (both places), StyLua, Selene, luau-lsp, CI. Studio captures by the owner.
5. Risks/DoD: the look is the owner's decision; the visual gate stays PENDING until real Studio screenshots and explicit approval. Stop before F3.

## Implemented

| File | Description |
|---|---|
| `src/shared/Visual/Primitives.luau` | Construction kit: box, cyl, ball, ellipsoid (SpecialMesh sphere), wedge, rod/beam between points, cushion, ring, capped Neon, Legendary light/particles, Root/PrimaryPart and attributes |
| `src/shared/Visual/Builders/{Modern,Gamer,Rustic,Minimalist,Luxury,Cozy}.luau` | 30 dedicated builders matching the doc 04 §4 design table |
| `src/shared/Visual/FurnitureFactory.luau` | Registry `builderId -> builder`; fails at require time if any catalog entry has no builder or any builder has no catalog entry |
| `src/shared/Visual/ModelInspector.luau` | Automatic QA; corner-based bounds (works headless); flags NaN CFrames |
| `src/shared/Visual/ShowroomGenerator.luau` | 6 × 5 labelled grid, idempotent, no economy/DataStore access |
| `src/shared/Visual/RarityVfx.luau` | Legendary idle tween on the tagged part only; cancelled on `Destroying` |
| `src/server/ShowroomPreview.server.luau` | Studio-only gate; prints build time, part totals and inspection |
| `showroom.project.json` | Showroom place (sets Workspace attribute `ShowroomPreview`) |
| `tests/support/RobloxLoader.luau`, `tests/visual.luau` | Headless Instance building in Lune; 10 visual tests |
| `tools/inspect_furniture.luau` | Writes `docs/reports/F2/showroom-inspection.txt` |
| GameConfig + seed, validator, data dictionary, CI, README, ADR-0005 | Supporting changes |

## Verified: source / build / automated tests

| Check | Exact command | Result |
|---|---|---|
| Deterministic tests | `lune run tests/run.luau` | **PASS**: `36 passed, 0 failed` |
| Builder QA | `lune run tools/inspect_furniture.luau` | **PASS**: 30 items, 0 failures, 561 furniture parts total |
| Rojo build | `rojo build default.project.json …` and `rojo build showroom.project.json …` | **PASS** |
| Showroom gate isolation | grep of the serialized attribute in both builds | **PASS**: present only in `Showroom.rbxlx` |
| Format / lint | `stylua --check src tests tools` / `selene src` | **PASS**: 0 errors, 0 warnings |
| Strict types | `luau-lsp analyze … src` | **PASS**: 0 diagnostics (it caught 21 real errors from mixed-type tables earlier; all fixed) |

## Verified: Roblox Studio runtime

- **NOT RUN.** The agent has no Studio access. Lune builds real Instances but does not render them.
- Owner steps: README "F2 showroom". Expected server log: `[Showroom] Built 30 items in … ms, 561 furniture parts, 3 idle animations, 0 QA failures`.

## Visual evidence

**NOT AVAILABLE**: pending owner captures (docs/16 §5): `showroom-all-30.png`, six `showroom-<style>.png` and runtime notes. The inspection table is available at `docs/reports/F2/showroom-inspection.txt`.

## Adversarial / security review

- No remotes and no economy changes. The showroom requires `RunService:IsStudio()` plus an opt-in that exists only in `showroom.project.json`, and a test guards the main project.
- Builders are cosmetic. Models carry `catalogId`/`rarity` attributes for display only; nothing server-trusted reads them.

## Performance / visual audit

| Rarity | Budget | Items: parts (incl. Root) |
|---|---|---|
| Common | 40 | modern_sofa 19, modern_lamp 15, gamer_sofa 21, gamer_table 17, rustic_bed 17, rustic_lamp 22, minimalist_sofa 14, minimalist_table 13, cozy_table 11, cozy_decor 15 |
| Uncommon | 45 | modern_bed 13, rustic_sofa 22, rustic_table 13, minimalist_bed 8, cozy_bed 15, cozy_lamp 13 |
| Rare | 55 | modern_table 16, gamer_bed 19, rustic_decor 15, minimalist_lamp 21, luxury_table 15, cozy_sofa 18 |
| Epic | 65 | modern_decor 28, gamer_lamp 27, minimalist_decor 8, luxury_sofa 36, luxury_lamp 19 |
| Legendary | 80 | gamer_decor 30, luxury_bed 31, luxury_decor 30 |

- Legendary effects: 1 PointLight (range 8, brightness 0.6) and 1 ParticleEmitter (5/s) per Legendary item; idle 0.15 studs at 0.3 Hz on one part. All values come from GameConfig.
- FPS and frame time: **not measured** (needs Studio). Build time is printed by the showroom script.
- Owner visual decision: **PENDING**.

## Acceptance matrix

| Criterion | Status | Evidence |
|---|---|---|
| 30 distinct builders registered by ID | PASS | factory test; require-time check |
| No palette swaps / duplicated geometry | PASS | unique signature test; ≥4 distinct part counts per category |
| ID / PrimaryPart / base pivot | PASS | inspector (Root at origin, invisible, non-colliding) |
| Category footprint within tolerance | PASS | inspector bounds vs `boundsToleranceRatio`/`boundsMinFillRatio` |
| Part budgets ≤ 40/45/55/65/80 | PASS | inspection table |
| No errors / leaks | PASS (headless) · NOT RUN (Studio) | 100-build stress; tween cancelled on destroy |
| Showroom 6×5, labels, idempotent | PASS (headless) · NOT RUN (Studio) | showroom test |
| Studio-only safeguard | PASS | gate + project guard test |
| Screenshots: all 30 + six rows | **NOT RUN** | owner |
| Owner visual approval | **PENDING** | owner |

## Known issues

| Severity | Issue | Impact | Next action |
|---|---|---|---|
| P1 | Look not yet seen by anyone | Builders may need art iteration | Owner reviews the showroom; per-item feedback |
| P2 | Corner-based bounds overstate round parts slightly | QA errs on the strict side | Accept; compare with `GetBoundingBox` in Studio if needed |
| P2 | Idle tween runs on the server in the preview | Replicated CFrame updates (3 parts) | Fine for Studio preview; move to the client in F4 world placement |
| P2 | `"../X"` string requires (Visual → shared) not yet run in Studio | Loud boot error if unsupported | Owner Play of `Showroom.rbxlx` confirms |

## Next phase (do not implement)

- F3: server RNG, inventory, reveal UI. **Blocked until owner visual approval of all 30 models.**
- **Explicit stop:** awaiting owner Studio review of the showroom.
