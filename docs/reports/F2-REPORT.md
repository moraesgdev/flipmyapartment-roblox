# Phase Report — F2 / Flip My Apartment

> **Status:** iteration 2 (art direction v2, ADR-0006) · source/build/automated PASS · Studio boot of iteration 1 confirmed by owner · **Visual gate: APPROVED by owner (2026-10-26, iteration 2)** · **Date:** 2026-10-26 · **Owner/agent:** Matheus / Claude · **Branch/commit:** `feat/f2-showroom` @ `d57129d` (+ approval record)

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
| Deterministic tests | `lune run tests/run.luau` | **PASS**: `40 passed, 0 failed` |
| Builder QA | `lune run tools/inspect_furniture.luau` | **PASS**: 30 items, 0 failures, 592 furniture parts total |
| Rojo build | `rojo build default.project.json …` and `rojo build showroom.project.json …` | **PASS** |
| Showroom gate isolation | grep of the serialized attribute in both builds | **PASS**: present only in `Showroom.rbxlx` |
| Format / lint | `stylua --check src tests tools` / `selene src` | **PASS**: 0 errors, 0 warnings |
| Strict types | `luau-lsp analyze … src` | **PASS**: 0 diagnostics (caught 21 mixed-type-table errors in iteration 1 and 2 loop-typing errors in iteration 2; all fixed) |

## Verified: Roblox Studio runtime

- **Iteration 1: run by owner (2026-10-26).** The showroom built and rendered all 30 items with labels (owner screenshots). The `"../X"` string requires work in Studio.
- **Iteration 2: NOT RUN.** Owner steps: README "F2 showroom". Expected server log: `[Showroom] Built 30 items in … ms, 592 furniture parts, 19 RGB parts, 3 idle animations, 0 QA failures`.

## Visual evidence

- Iteration 1 (real Studio, owner): `F2/iteration-1-showroom-top.png`, `F2/iteration-1-showroom-front.png`. These led to the iteration 2 feedback.
- Iteration 2: **the owner reviewed it in their own Studio session and approved it in chat on 2026-10-26** ("aprovo o visual dos 30 móveis"). Iteration 2 screenshots were **not provided** to the agent, so the docs/16 §5 capture set (`showroom-all-30.png`, six `showroom-<style>.png`) is incomplete. The approval is the owner's product decision; the missing captures are recorded as a known gap.
- Builder QA table: `docs/reports/F2/showroom-inspection.txt`.

## Iteration 2 — owner feedback and art direction v2

**Owner feedback on iteration 1 (paraphrased):** good, but it does not look like an RNG game. It is missing RGB on Gamer items, luxury on the rarest items and a powerful, professional finish. The owner chose the **Intenso** level (ADR-0006).

| Change | Where |
|---|---|
| Scene: Future lighting, bloom, color correction, atmosphere | project files + `Visual/LightingSetup.luau`, applied by `Main.server` |
| Rarity language: sparkles (Rare 2/s, Epic 4/s, Legendary 8/s) and light (Epic r6, Legendary r12) in the rarity color, on one `RarityAura` part per Rare+ item | `Primitives.finish` |
| Neon caps per rarity (Epic 4, Legendary 6) plus Gamer RGB bonus (+3) | `GameConfig.visual`, `Primitives.neonCap` |
| Animated RGB on every Gamer item (19 parts), one central loop | `kit.rgb`, `RarityVfx.startRgbCycle` |
| Luxury: medallions, gold posts with crystal finials, gold rims, warm Neon glow; metal and glass reflectance | `Builders/Luxury.luau`, `Primitives.configure` |
| Showroom: spacing 14, rarity-trimmed podiums, stud-sized labels (no overlap) with Epic/Legendary gradient, style and category headers | `ShowroomGenerator.luau` |

## Adversarial / security review

- No remotes and no economy changes. The showroom requires `RunService:IsStudio()` plus an opt-in that exists only in `showroom.project.json`, and a test guards the main project.
- Builders are cosmetic. Models carry `catalogId`/`rarity` attributes for display only; nothing server-trusted reads them.

## Performance / visual audit

| Rarity | Budget | Items: parts (incl. Root) |
|---|---|---|
| Common | 40 | modern_sofa 19, modern_lamp 15, gamer_sofa 22, gamer_table 18, rustic_bed 17, rustic_lamp 22, minimalist_sofa 14, minimalist_table 13, cozy_table 11, cozy_decor 15 |
| Uncommon | 45 | modern_bed 13, rustic_sofa 22, rustic_table 13, minimalist_bed 8, cozy_bed 15, cozy_lamp 13 |
| Rare | 55 | modern_table 17, gamer_bed 20, rustic_decor 16, minimalist_lamp 22, luxury_table 18, cozy_sofa 19 |
| Epic | 65 | modern_decor 29, gamer_lamp 28, minimalist_decor 9, luxury_sofa 40, luxury_lamp 22 |
| Legendary | 80 | gamer_decor 31, luxury_bed 39, luxury_decor 32 |

- Counts include Root and, for Rare+, the invisible `RarityAura`. Effects per tier follow ADR-0006: 14 emitters and 8 lights across the showroom (6 Rare, 5 Epic, 3 Legendary), 19 RGB parts, 3 idle parts. All values come from GameConfig.
- FPS and frame time: **not measured** (needs Studio). Build time is printed by the showroom script.
- Owner visual decision: **APPROVED** (iteration 2, 2026-10-26).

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
| Screenshots: all 30 + six rows | PARTIAL | iteration 1 overview captures only; iteration 2 captures not provided |
| Owner visual approval | **PASS** | owner approval in chat, 2026-10-26 (iteration 2) |

## Known issues

| Severity | Issue | Impact | Next action |
|---|---|---|---|
| P1 | Effects and Future lighting cost unmeasured | Possible FPS drop on low-end mobile with many Rare+ items | Measure in Studio (MicroProfiler) and on a phone during F4 apartment QA |
| P2 | Iteration 2 screenshots missing from the evidence set | Visual regressions harder to compare later | Capture `showroom-all-30.png` + six rows on the next Studio session |
| P2 | Corner-based bounds overstate round parts slightly | QA errs on the strict side | Accept; compare with `GetBoundingBox` in Studio if needed |
| P2 | Idle tween and RGB loop run on the server in the preview | Replicated CFrame/color updates (3 + 19 parts) | Fine for Studio preview; run on the client for the F4 apartment |

## Next phase (do not implement)

- F3: server RNG, inventory, reveal UI. **Unblocked**: the owner approved the 30 models and authorized F3 ("Pode seguir").
