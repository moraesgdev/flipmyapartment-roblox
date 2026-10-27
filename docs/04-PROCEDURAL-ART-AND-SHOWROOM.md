# 04 — 3D Visual Direction, Procedural Builders & Showroom QA

## 1. Art direction: premium collectible toy

**Target look:** modern Roblox tycoon, stylized low-poly, deliberate proportions, thick material readability, polished silhouettes, controlled light. Geometry should communicate a **product category and stylistic language** from three camera distances. The result should resemble a cohesive line of collectible miniature furniture, **not unmodified cubes with color changes**.

**Material system:** `Enum.Material.SmoothPlastic`, `Wood`, `WoodPlanks`, `Fabric`, `Neon` and occasional `Glass` or `Metal` where appropriate. Colors are read from `GameConfig.visual.colorsByStyle`. All six styles contain four baseline swatches there: body, secondary, highlight and contrast. Use color variation as secondary to **geometry**; 30 recolored versions of five shared objects fail the visual gate.

**Typography:** showroom tags use readable unbranded UI typography, one line item name + secondary line rarity/style/category. Avoid clutter, image decals requiring unverified external asset IDs, copyrighted brands and neon oversaturation. Respect contrast for mobile viewing.

## 2. Scale and geometry conventions

The source measurements are meters, converted into Roblox studs with a single `studsPerMeter` (5.5 since ADR-0009; models are authored at 3 and scaled at build time). Common reference dimensions:

| Category | Nominal size in meters (W × D × H) | Studs at the original scale 3 (×1.833 at 5.5, ADR-0009) |
|---|---|---|
| Sofa | 2.20 × 0.90 × 0.85 | 6.60 × 2.70 × 2.55 |
| Bed | 2.00 × 1.60 × 0.75 | 6.00 × 4.80 × 2.25 |
| Table | 1.40 × 0.80 × 0.75 | 4.20 × 2.40 × 2.25 |
| Lamp | 0.45 × 0.45 × 1.65 | 1.35 × 1.35 × 4.95 |
| Decor | 0.65 × 0.65 × 0.85 | 1.95 × 1.95 × 2.55 |

Styles may modify subpart composition and localized proportions but must not violate the configured footprint/placement reservation without an explicit recorded exception. Store grid occupancy as integer cell sizes rounded up from nominal dimensions plus safety margin.

**World axes:** +Y up, +Z front by convention. `model:GetPivot()` must be at **bottom-center of contact footprint**, not the mesh center. Add a tiny, invisible anchored `Root` BasePart as the `PrimaryPart`; its pivot sits at bottom-center. Count it toward part budget. Parent all geometry into the `Model`; call `Model:PivotTo(targetCFrame)` for final placement. Root must be noncollidable, nonqueryable, non-touchable and invisible. Use `Model:GetBoundingBox()` for independent physical QA; do not mistake PrimaryPart placement for correct visual bounding geometry. Avoid physics jitter by anchoring decorative parts.

## 3. Visual construction library

Implement a small set of reusable primitives (not a pile of near-duplicate independent factory code):

- `makeRoundedBlock`: bevel illusion using inset faces + slim cylinder edges or wedges; avoid huge part count for every corner.
- `makeCylinderLeg`, `makeTaperedLeg`, `makePanel`, `makeSoftCushion`: surface and silhouette accents.
- `makeFabricSeat`, `makePillow`, `makeHeadboard`, `makeDomeShade`: category-specific controlled pieces.
- `makeNeonAccent`: explicit maximum, non-collidable, limited brightness.
- `makeBaseRoot`: ensures consistent pivot, `PrimaryPart`, model attributes and part counts.
- `makeLabel`: showroom-only `BillboardGui`/`SurfaceGui`, not included in production model part counts.

Avoid runtime `UnionAsync` for common builders: its cost and geometry unpredictability are not justified by a low-poly target unless explicitly profiled and shown superior. Unions can be used when advantageous, after measurement. `MeshPart` dependencies and imported external assets are not part of the procedural-only requirement.

## 4. Thirty furniture designs — uniquely identifiable

The IDs here correspond 1:1 to `data/furniture-catalog.seed.json`; naming is immutable after F1 approval.

| Style | Sofa | Bed | Table | Lamp | Decor |
|---|---|---|---|---|---|
| **Modern** | `modern_sofa`: modular low back, split cushions, metal feet | `modern_bed`: floating platform, thin headboard, layered pillows | `modern_table`: transparent inset, angled metal base | `modern_lamp`: long arch with offset dome | `modern_decor`: asymmetric ring sculpture |
| **Gamer** | `gamer_sofa`: pixel-like segmented armrests, distinct seams | `gamer_bed`: RGB headboard, framed pod silhouette | `gamer_table`: console desk with cable channel and support riser | `gamer_lamp`: hexagonal pulse light column | `gamer_decor`: multi-level holo totem, floating element |
| **Rustic** | `rustic_sofa`: exposed timber frame, deep soft cushions | `rustic_bed`: plank headboard, quilt strip | `rustic_table`: solid top with diagonal cross braces | `rustic_lamp`: wood lantern with cage and diffuser | `rustic_decor`: sculpted timber totem |
| **Minimalist** | `minimalist_sofa`: organic continuous cushion silhouette | `minimalist_bed`: extra-low Zen platform, one strong edge line | `minimalist_table`: very thin top, tapered rounded legs | `minimalist_lamp`: cantilever lamp with halo ring | `minimalist_decor`: stacked balanced stones |
| **Luxury** | `luxury_sofa`: rounded Chesterfield form with tuft details | `luxury_bed`: tall imperial tufted headboard | `luxury_table`: pale stone top, metallic base | `luxury_lamp`: faceted crystal lampshade | `luxury_decor`: gilded ring crown and floating centerpiece |
| **Cozy** | `cozy_sofa`: plump cloud cushions, oversoft arms | `cozy_bed`: thick bedding and pillow pile | `cozy_table`: organic hearth-like rounded tabletop | `cozy_lamp`: fabric cylindrical shade with gentle warm hue | `cozy_decor`: stacked books + folded blanket |

### Style signature rules

- **Modern:** horizontal silhouettes, cool material contrast, narrow structural accents; avoid excessive ornament.
- **Gamer:** crisp angles and lines, limited electric Neon highlights; no overbearing RGB on every item.
- **Rustic:** visible wood grain material, thicker joins and small constructive details.
- **Minimalist:** smooth continuous surfaces and negative space; lower part count preferred but silhouettes must remain intentional.
- **Luxury:** richer trim/tuft geometry, contrasting premium materials, restrained gold, selective effects.
- **Cozy:** rounded soft volume, fabrics, warm palette, layered cushions/blankets.

## 5. Rarity expression (RNG rarity language — ADR-0006)

> Updated 2026-10-26 by ADR-0006 (owner chose the "Intenso" level after the first showroom review). Every number below lives in `GameConfig.visual` (`neonMaxPartsByRarity`, `gamerStyleNeonBonusParts`, `rarityEffects`, `rarityColors`); the table restates the baseline.

| Tier | Visual treatment | Neon cap | Effects (rarity color) | Hard limit |
|---|---|---|---|---|
| Common | polished silhouette and one material highlight | 0 | none | ≤40 BaseParts total |
| Uncommon | extra seams/trim details | 0 | none | ≤45 BaseParts |
| Rare | material contrast and characteristic subassembly | 0 | 2 sparkles/s | ≤55 BaseParts |
| Epic | Neon accents | 4 | 4 sparkles/s + PointLight range 6, brightness 0.8 | ≤65 BaseParts |
| Legendary | Neon accents, idle on one subassembly | 6 | 8 sparkles/s + PointLight range 12, brightness 1.2 | ≤80 BaseParts |

Gamer items add up to `gamerStyleNeonBonusParts` (3) hue-cycling RGB Neon parts at any rarity. Sparkles and lights sit on one invisible `RarityAura` part per Rare+ item (counted in the budget, excluded from bounds QA). Legendary idle: `idle amplitude ≤ 0.15 studs` and `idle ≤ 0.3 Hz`. If animated, animate *one isolated decorative part* rather than full model world transform to avoid moving occupancy/collision unexpectedly. Avoid per-instance `RunService.Heartbeat` loops: batch/update at a low centralized frequency (RGB uses one central loop) or use TweenService with cleanup. Disable particles and idle in thumbnail/test contexts as appropriate. Do not claim low cost without a Studio performance reading.

## 6. Required builder contract

```luau
--!strict
export type BuildOptions = {
    preview: boolean?,
    effectsEnabled: boolean?,
}

-- Each dedicated builder returns an anchored, validated Model.
export type FurnitureBuilder = (options: BuildOptions) -> Model
```

Every builder MUST satisfy:

1. Creates one model, with exact stable `catalogId` attribute and exactly one valid root `PrimaryPart`.
2. Places pivot at the floor-contact center, with correct forward orientation and no geometry unintentionally below the floor.
3. Only uses supported materials and config-driven colors/numerical styling.
4. Fits configured category dimensions within an explicitly documented tolerance; visually cohesive but not identical to other same-category builders.
5. Meets rarity part budget (count descendant `BasePart`s, including invisible root and unions).
6. Creates no active scripting behavior that survives model destruction; clean up event connections/tweens/emitters.
7. Works in both server world and local `ViewportFrame` preview without requiring client authority.
8. Can build 100 instances in a deterministic automated stress test without errors or leaked references.

## 7. Showroom specification — hard F2 gate

Build a Studio-only visualization **separate from the live gameplay apartment**. Recommended organization: **six rows (styles) × five columns (categories)** with equal offsets and a clean neutral floor. Every item has readable name, rarity, and style/category tag. The rarest items may show VFX but effects must not obscure geometry.

Showroom generation is idempotent: re-run destroys/replaces the existing `Showroom` model, never stacks duplicates. Only runs if `RunService:IsStudio()` **AND** `GameConfig.debug.showroomEnabled` is true. It does not grant furniture, spend coins or alter DataStores. It must not be live in published public places. No external mesh/asset IDs required.

**Visual review deliverables:**
- One top/diagonal screenshot that shows **all 30 items and labels**.
- Six closer screenshots, one per style, each showing five items together.
- Optional 30 zoomed snapshots if owner requests quality changes; screenshots must reflect *real Studio output*, not AI-generated concept art.
- One builder QA summary listing 30 IDs, part counts, dimensions, pivot validation, parent hierarchy and warnings.
- Runtime note: Studio version, device/graphics quality if known, whether VFX and labels were actually tested.

**Automatic F2 fail:** missing a builder; 30 palette swaps; generic raw-box furniture; missing PrimaryPart/pivot; one item over part budget; effects leaking; showroom only partially generated; fake screenshot or no visual evidence while claiming visual approval.

## 8. Performance QA

Measure total BaseParts per item, 30-model showroom count, peak part count in a crowded apartment and graphical frame time on supported devices in Studio. Instrument construction time for building all items. Define perf targets only with observed baseline and appropriate test hardware; the listed part budgets are **hard model constraints**, not proof of stable FPS.
