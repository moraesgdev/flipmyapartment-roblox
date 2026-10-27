# ADR-0006 — Art direction v2: RNG rarity language, Gamer RGB and scene lighting

- **Status:** Accepted (owner chose the "Intenso" level on 2026-10-26; visual approval still pending)
- **Date:** 2026-10-26
- **Affected phases:** F2 onward (F3 reveal UI reuses the rarity colors)
- **Supersedes:** the rarity table in `docs/04` §5 and the Legendary caps in the F1 GameConfig

## Context

The owner's first Studio review of the showroom (F2, iteration 1) found the lineup correct but flat. It "does not look like an RNG game": the Gamer items have no RGB, the rarest items do not read as luxurious, and the set lacks a powerful, professional finish. The causes found:

1. Default Roblox lighting: no bloom, so Neon does not glow; Voxel-era shading, so metal looks dull.
2. Neon was restricted to Epic+ (≤2 parts), although `docs/04` style rules ask for "electric Neon highlights" on Gamer items.
3. Only Legendary items had any effect, held to the frozen "restrained" caps (5 particles/s, light range 8, brightness 0.6), so rarity had no visible progression.
4. Showroom labels were fixed-pixel BillboardGuis and overlapped at overview distance.

## Options

The owner was offered three intensity levels: Moderado, Intenso (recommended) and Máximo (adds a light beam on the podium and 15 particles/s). The owner chose **Intenso**.

## Decision

All values live in `GameConfig.visual` and the seed (parity-tested):

| Tier | Neon cap | Sparkles/s (rarity color) | PointLight (range / brightness) | Other |
|---|---|---|---|---|
| Common | 0 | — | — | matte podium trim |
| Uncommon | 0 | — | — | glowing podium trim |
| Rare | 0 | 2 | — | |
| Epic | 4 | 4 | 6 / 0.8 | |
| Legendary | 6 | 8 | 12 / 1.2 | one isolated idle part (0.15 studs, 0.3 Hz) |

- **Gamer style bonus:** +3 Neon parts at any rarity, used as hue-cycling RGB accents (`kit.rgb`). A single central loop drives the color cycle (`RarityVfx.startRgbCycle`, 15 Hz, 0.25 cycles/s), so there is no per-part Heartbeat.
- **One color language:** `visual.rarityColors` (previously `rarityLabelColors`) drives labels, sparkles, lights and podium trim, and F3 will reuse it in the reveal UI.
- **Rarity aura:** Rare+ items get one invisible `RarityAura` part that hugs the geometry and carries the emitter and light. It counts toward the part budget, is excluded from bounds QA and always exists, so part counts do not depend on whether effects are on.
- **Materials:** Metal gets `metalReflectance` 0.15 and Glass gets `glassReflectance` 0.25. Luxury gains gold medallions, posts, rims, crystal finials and a warm Neon glow.
- **Scene:** `Lighting.Technology = Future` in both Rojo projects, because the property is not scriptable. Bloom, color correction, atmosphere, ambient and clock come from `visual.lighting`, applied idempotently by `LightingSetup` at server boot.
- **Showroom:** spacing 14, rarity-trimmed podiums, stud-sized labels with a rarity gradient (Epic and Legendary), and row (style) and column (category) headers.

## Consequences

- Rarity reads at a glance (color, sparkles, light, glow). This deliberately moves away from `docs/04`'s "restrained" wording at the owner's request.
- **Performance cost (unmeasured):** effects scale with how many Rare+ items are placed. The worst case is 24 placed slots, all Legendary: 24 lights and about 192 sparkles/s. Future lighting is heavier on low-end mobile, which Roblox downgrades automatically. This must be measured in Studio and on a device before release; the F4/F6 apartment QA tracks it.
- The RGB loop runs on the server in the Studio showroom (replicates color changes). For the real apartment (F4), it must run on the client.
- `visual.epicNeonMaxAccentParts` and the `legendary*Max` light/particle keys were removed in favor of the per-rarity tables. Nothing outside the visual layer read them.

## Rollback / reversibility

Lower the values in `GameConfig.visual` (no code change), or set `neonMaxPartsByRarity` and `rarityEffects` back to the v1 values. Removing the `Lighting` node from the project files restores default lighting.

## Verification / acceptance

- `lune run tests/run.luau`: each rarity gets exactly its configured sparkles and light in its rarity color, the effects escalate across tiers, the Neon cap plus the Gamer bonus are enforced at build time, every Gamer item has RGB and no other style does, metal and glass reflectance are applied, lighting setup is idempotent, and the 30 models pass inspection.
- Studio: the owner reviews `build/Showroom.rbxlx`; the F2 visual gate stays PENDING until approval.
