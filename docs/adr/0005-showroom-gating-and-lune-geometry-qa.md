# ADR-0005 — Showroom gating by project file and headless geometry QA

- **Status:** Accepted (visual gate still requires owner approval in Studio)
- **Date:** 2026-10-26
- **Affected phases:** F2 onward

## Context

1. `docs/13` §3 enables the showroom by flipping `GameConfig.debug.showroomEnabled` locally and reverting it afterwards. That edit is easy to forget and commit, and the F1 validator rejects a committed `true`.
2. The F2 gate needs an automatic builder inspection: part budgets, pivot, bounds and duplicate detection. Studio is the only place `Model:GetBoundingBox`/`GetPivot` exist, and the agent has no Studio access.

## Options

1. Flip the config flag by hand (documented flow). Low effort, but risks a committed debug flag and still needs Studio for every QA pass.
2. **A separate Rojo project (`showroom.project.json`) that sets a Workspace attribute `ShowroomPreview = true`, plus builders that place parts by CFrame only, so Lune can build and inspect them.**
3. A Studio plugin that triggers the showroom. Adds a tool outside scope.

## Decision

- `ShowroomPreview.server.luau` runs only when `RunService:IsStudio()` **and** either `GameConfig.debug.showroomEnabled` or the Workspace attribute `ShowroomPreview == true` is set. Only `showroom.project.json` sets the attribute, and a test guards that `default.project.json` never does.
- Builders never call `PivotTo`/`GetPivot`. `ModelInspector` computes bounds from part corners and also flags non-finite CFrames. The same inspector runs in Lune (tests, CI, `tools/inspect_furniture.luau`) and in Studio, where it prints in the showroom output.
- `RarityVfx` (TweenService) is Roblox-only and is not loaded in Lune.

## Consequences

- No config edit is needed to review art, and the live place never contains the attribute.
- Geometry contracts are checked on every push. **How the models look is still only provable in Studio**, so the visual gate stays PENDING until owner screenshots and approval.
- Corner-based bounds are conservative for cylinders, balls and ellipsoids, so they may slightly overstate extents and never understate them.

## Rollback / reversibility

Delete `showroom.project.json` and the attribute check to fall back to the config flag. Builders keep working because CFrame placement is valid in Roblox.

## Verification / acceptance

- `lune run tests/run.luau`: 30 builders pass inspection, signatures are unique, effects stay within caps, the showroom is idempotent and a 100-build stress run completes.
- `build/Showroom.rbxlx` carries the attribute; `build/FlipMyApartment.rbxlx` does not (checked by grep on the serialized attribute).
- Studio: owner runs `build/Showroom.rbxlx` (see F2 report).
