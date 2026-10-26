# ADR-0008 — Blender-built meshes replace Part-built furniture

- **Status:** Proposed. The owner approved the art direction and the 30 Blender models. The Roblox import method and the runtime switch are pending.
- **Date:** 2026-10-26
- **Affected phases:** F2 art (re-opened by the owner), F4 placement onward
- **Supersedes, once accepted:** the "procedural-only, no MeshPart/asset ids" rule in `docs/04` §3 and the 40–80 BasePart budgets as the main art constraint

## Context

The owner approved the F2 Part-built showroom, then asked for higher-quality, more exclusive models made in Blender. A three-item pilot (gamer_sofa, luxury_bed, cozy_sofa) was approved, followed by all 30 items. Parts cannot express chamfers, real tufting, soft cushions or draped cloth at acceptable part counts. Meshes can.

## Decision (proposed)

- **Source of truth:** `tools/blender` (Python run in Blender 4.5 headless). Every model is code; no hand-edited `.blend` files. `build.py` exports `<id>.fbx` and a `<id>.json` manifest; `lineup.py` renders review images.
- **One slot = one MeshPart.** A Roblox MeshPart has a single Color and Material, so each item is split into 2–9 slot meshes. Slot colors are palette keys (`body`, `secondary`, …) or literals, resolved from GameConfig at runtime. Rarity effects, RGB hue cycling (`rgbN` slots, `rgbPhase`) and the Legendary idle part (`orb` / `crystal` / `gem` slot) keep working.
- **Budgets:** at most 12k triangles per item (decimation targets 10k; Roblox allows 20k per MeshPart). Bounds stay within the category nominal size ±10% and above 60% fill, with nothing below the floor (checked by `build.py`, mirroring `ModelInspector`).
- **Units and axes:** 1 Blender unit = 1 stud; X = width, -Y = front, Z = up; FBX exported Y-up, -Z forward. **Must be verified on first import** (scale and facing).

## Options for getting meshes into Roblox (owner decision)

1. **Manual import:** the owner imports the 30 FBX files through the Studio 3D Importer and the asset ids are recorded in a mapping file. Simple, no credentials; about 30 manual steps per art revision.
2. **Open Cloud upload:** the owner creates an API key with asset permissions, stored outside the repository; a script uploads the FBX files and writes the mapping. Repeatable; needs key handling.

## Consequences

- Runtime needs a mesh-backed factory (MeshParts from asset ids + slot colors) that keeps the `FurnitureFactory.build(catalogId)` contract, Root pivot, attributes and rarity aura. `ModelInspector` must accept MeshParts (count per budget, bounds from the MeshPart size).
- The Part builders stay as the fallback until the mesh path passes Studio QA.
- Performance must be measured in Studio (draw calls per item are about the slot count; triangle cost is new).

## Verification

- `blender -b --factory-startup -P tools/blender/build.py`: 30/30 PASS (bounds, floor, triangles).
- Review renders: `docs/reports/blender-art/` (Blender Eevee renders, not Studio captures).
- Pending: Studio import of at least one item to confirm scale, facing and slot colors.
