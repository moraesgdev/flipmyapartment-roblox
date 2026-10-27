# ADR-0008 — Blender-built meshes replace Part-built furniture

- **Status:** Accepted (2026-10-26). The owner approved the 30 Blender models and imported them manually; the runtime uses them, with the Part builders as fallback. In-game Studio look is not yet confirmed.
- **Date:** 2026-10-26
- **Affected phases:** F2 art (re-opened by the owner), F4 placement onward
- **Supersedes:** the "procedural-only, no MeshPart/asset ids" rule in `docs/04` §3 and the 40–80 BasePart budgets as the main art constraint

## Context

The owner approved the F2 Part-built showroom, then asked for higher-quality, more exclusive models made in Blender. A three-item pilot (gamer_sofa, luxury_bed, cozy_sofa) was approved, followed by all 30 items. Parts cannot express chamfers, real tufting, soft cushions or draped cloth at acceptable part counts. Meshes can.

## Decision

- **Source of truth:** `tools/blender` (Python run in Blender 4.5 headless). Every model is code; no hand-edited `.blend` files. `build.py` exports `<id>.fbx` and a `<id>.json` manifest; `lineup.py` renders review images.
- **One slot = one MeshPart.** A Roblox MeshPart has a single Color and Material, so each item is split into 2–9 slot meshes. Slot colors are palette keys (`body`, `secondary`, …) or literals, resolved from GameConfig at runtime. Rarity effects, RGB hue cycling (`rgbN` slots, `rgbPhase`) and the Legendary idle part (`orb` / `crystal` / `gem` slot) keep working.
- **Budgets:** at most 12k triangles per item (decimation targets 10k; Roblox allows 20k per MeshPart). Bounds stay within the category nominal size ±10% and above 60% fill, with nothing below the floor (checked by `build.py`, mirroring `ModelInspector`).
- **Units and axes:** 1 Blender unit = 1 stud (verified on import: modern_sofa 6.60 × 2.15 × 2.75 studs). The imported meshes face -Z with headboards at +X, so `MeshAssembler` applies a fixed 180° Y rotation (`IMPORT_ROTATION`) to match the game convention (+Z front). This is a rotation, not a mirror; a test locks it.
- **Import (owner decision): manual.** The owner imported the 30 FBX files with the Studio 3D Importer and saved them as `assets/FurnitureMeshes.rbxm`. Rojo maps that file to `ReplicatedStorage.FurnitureMeshes` in both projects. Mesh assets live on the owner's account.
- **Runtime:** `FurnitureFactory.build` clones the item's template, normalizes it to the floor-contact center, applies slot Color, Material, Reflectance, transparency, RGB phase and the idle tag from the generated `MeshSlots.luau` (`tools/gen_mesh_slots.luau` reads the Blender manifests), then runs the same `kit.finish()` (Root pivot, attributes, rarity aura). A missing or mismatched template falls back to the Part builder and is reported by `FurnitureFactory.meshIssues()`; it never crashes a reveal.

## Options for getting meshes into Roblox (owner chose 1)

1. **Manual import:** the owner imports the 30 FBX files through the Studio 3D Importer and the asset ids are recorded in a mapping file. Simple, no credentials; about 30 manual steps per art revision.
2. **Open Cloud upload:** the owner creates an API key with asset permissions, stored outside the repository; a script uploads the FBX files and writes the mapping. Repeatable; needs key handling.

## Consequences

- `ModelInspector` now accepts MeshParts (they count toward the part budget; bounds come from the MeshPart size).
- Changing a model means: edit `tools/blender`, rebuild, regenerate `MeshSlots`, re-import the changed FBX in Studio and save the `.rbxm` again. Slot names are the contract; renaming a slot needs both sides.
- Performance must be measured in Studio (draw calls per item are about the slot count; triangle cost is new).

## Verification

- `blender -b --factory-startup -P tools/blender/build.py`: 30/30 PASS (bounds, floor, triangles).
- Review renders: `docs/reports/blender-art/` (Blender Eevee renders, not Studio captures).
- `lune run tests/run.luau`: the 30 templates match MeshSlots, all 30 assemble from meshes and pass inspection, the front faces +Z (a mutation removing the rotation is caught), colors and materials come from config, RGB appears only on Gamer, a broken template falls back to parts, and the mesh showroom passes.
- Pending: an owner Studio check of the showroom with meshes (colors, glass and Neon look).
