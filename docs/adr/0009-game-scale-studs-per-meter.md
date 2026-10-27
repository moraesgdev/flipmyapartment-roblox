# ADR-0009 — Game scale 5.5 studs per meter, authored at 3

- **Status:** Accepted (owner request, 2026-10-26)
- **Date:** 2026-10-26
- **Affected phases:** F2 art, F4 apartment/grid onward

## Context

After the mesh showroom review, the owner found the furniture too small next to the Roblox avatar. The baseline was `studsPerMeter = 3` (`PROMPT_MESTRE`, `docs/04` §2): a realistic scale, but the default avatar (~5 studs) makes realistic furniture read as dollhouse-sized. The game is about furnishing an apartment, so the furniture needs presence.

## Decision

- `GameConfig.placement.studsPerMeter = 5.5` (×1.833). First raised to 4.5; after a second review the owner asked for more room for future sitting/lying NPC and visitor animations. At 5.5 the sofa is 12.1 studs wide with a ~2.3-stud seat (just above the ~2-stud R15 leg); 6+ would leave avatars' feet dangling. The bed becomes 11 × 8.8 studs.
- Everything is **authored at 3 studs/m** (`Primitives.AUTHORED_STUDS_PER_METER`, mirrored in `tools/blender/fma/lib.py`). `kit.finish()` uniformly scales the built model by `studsPerMeter / 3` about its floor-contact origin before the rarity aura is added. The imported meshes therefore need no re-export or re-import; the game scale is a config value.
- Apartment tiers scale by the same factor (55×44, 77×55, 99×66 studs; grid-aligned), so the occupancy ratios of `docs/02` §4 keep the same balance. Unlock costs are unchanged.
- The showroom spacing goes 14 → 24, the origin moves to z = −30 and the labels grow to 10 × 3.2 studs.

## Consequences

- Category nominal sizes, the inspector bounds, podiums and reveal camera framing all derive from the config scale and follow automatically.
- Grid cells (`gridSizeStuds = 0.5`) stay the same size, so items cover more cells; the F4 placement math uses the scaled nominal sizes.
- Legendary effect ranges were tuned at the old scale; light range 12 is relatively smaller now. Revisit if the owner finds them weak.

## Verification

`lune run tests/run.luau`: all tests pass at 5.5. A test fixes the mesh sofa width at 6.6 × scale factor. The inspector validates every item against the scaled nominal sizes. Studio look: owner check pending.
