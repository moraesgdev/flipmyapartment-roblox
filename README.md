# Flip My Apartment

**Engineering specification / AI-agent handoff package · Draft v1.0 · 2026-10-26**  
Roblox Studio · Luau `--!strict` · Rojo v7 · server-authoritative economy

> **Status:** specification, data seeds and Rojo layout only. **This is not a playable game and no runtime tests have been claimed.** It is the implementation contract for phased development. The game title is provisional.

## The experience

Roll for furniture, build a stylized apartment, then negotiate with NPC customers whose preferences actually influence their bids. Sell the placed furniture for coins and invest in luck, faster rolls, auto-roll, more placement slots and larger apartment tiers. Six customer profiles, thirty procedural pieces, five rarities and a rare Magnate buyer define the MVP.

## How to use

1. Open the project folder in your agent workspace.
2. Copy **`PROMPT_MESTRE.md`** as the first instruction to Codex/Claude (or reference it directly).
3. Keep **`AGENTS.md`** committed as the general repository contract.
4. The agent must **read docs and seed files first**, implement **only F1**, produce a verification report and stop.
5. F2 must deliver the complete 30-model showroom for your personal visual review; no F3 until visual approval.

## Repository map

```text
flip-my-apartment-engineering/
├── PROMPT_MESTRE.md             # Primary prompt to copy to the agent
├── PROMPT_PARA_COPIAR_PTBR.md   # Portuguese quick-start prompt
├── AGENTS.md                    # Persistent code-agent rules
├── CLAUDE.md                    # Thin Claude pointer: no duplicated policy
├── README.md                    # Entrypoint and status
├── default.project.json         # Rojo v7 DataModel map (scaffold)
├── data/
│   ├── game-config.seed.json    # Single baseline for numerical game tuning
│   ├── furniture-catalog.seed.json # Exactly 30 unique furniture records
│   └── customer-profiles.seed.json # Six buyer personalities
├── docs/
│   ├── 00-PRODUCT-AND-SCOPE.md
│   ├── 01-ARCHITECTURE.md
│   ├── 02-GAMEPLAY-AND-BALANCE.md
│   ├── 03-NETWORK-AND-SECURITY.md
│   ├── 04-PROCEDURAL-ART-AND-SHOWROOM.md
│   ├── 05-PERSISTENCE.md
│   ├── 06-USER-EXPERIENCE.md
│   ├── 07-PHASE-GATES.md
│   ├── 08-QA-AND-EVIDENCE.md
│   ├── 09-WORKFLOW-AND-RELEASE.md
│   ├── 10-DECISIONS-AND-RISKS.md
│   ├── 11-DATA-DICTIONARY.md
│   ├── 12-TRACEABILITY.md
│   ├── 13-ENVIRONMENT-SETUP.md
│   ├── 14-REFERENCE-SOURCES.md
│   ├── 15-IMPLEMENTATION-BLUEPRINT.md
│   ├── 16-ART-REVIEW-RUBRIC.md
│   ├── 17-BALANCE-SIMULATOR-SPEC.md
│   └── adr/                    # Architecture decision records
├── templates/                   # Phase report, review and evidence templates
├── tools/validate_spec.py      # Executable specification consistency check
├── SPEC_VALIDATION_REPORT.txt   # Captured design-only validator output
└── src/{server,client,shared}/  # Placeholder paths for F1 to populate
```

## Frozen business decisions

| Decision | Baseline |
|---|---|
| Rarity weights | 60 / 25 / 10 / 4 / 1 (%) |
| Pity | Epic+ guaranteed on 50th consecutive roll without Epic+ |
| Catalog | Exactly 30 items; 6 styles x 5 categories |
| Buyer profiles | Six total, one per style; Magnate is the rare Luxury specialist |
| Magnate frequency | 1 arrival per 1,800 active seconds on average; stochastic |
| Sale | Consumes all furniture placed in the sold listing |
| Placement slots | Placed furniture capacity, not multiple simultaneous apartments |
| Configuration | All tunable numeric values in GameConfig; no game-math magic numbers |
| 3D visual | Low-poly premium toy; unique silhouettes; 40–80 parts per item by rarity |
| Architecture | Rojo; strict typed Luau; server authoritative; ProfileStore for durable data |

## Development setup (F1, verified on Windows 11)

Tools are pinned in `rokit.toml` (Rojo 7.7.1, StyLua 2.6.0, Selene 0.32.0, luau-lsp 1.70.1, Lune 0.11.1).

1. Install [Rokit](https://github.com/rojo-rbx/rokit) 1.2.0 and run `rokit install` in the repository root.
2. Run the checks below from the repository root:

```bash
lune run tests/run.luau
```

```bash
mkdir -p build && rojo build default.project.json -o build/FlipMyApartment.rbxlx
```

```bash
stylua --check src tests
```

```bash
selene src
```

3. Type-check in strict mode. The Roblox definitions file is downloaded into the git-ignored `.tooling/` folder:

```bash
rojo sourcemap default.project.json -o sourcemap.json
```

```bash
mkdir -p .tooling && curl -sL -o .tooling/globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.70.1/scripts/globalTypes.d.luau
```

```bash
luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json --definitions=@roblox=.tooling/globalTypes.d.luau src
```

> luau-lsp 1.70.1 fails silently ("path does not exist") when the working directory path contains non-ASCII characters (e.g. `Organização`). Run it from an ASCII path, such as a directory junction, until this is fixed upstream. See ADR-0004.

4. **Studio (NOT RUN by the agent):** open `build/FlipMyApartment.rbxlx` (or `rojo serve` + plugin), press Play and expect `[Boot] Data valid: config v1, 30 furniture, 6 customers` in the server output and `[Client] Shared contracts loaded: 30 furniture, 6 customers` in the client output.

## F5 selling (Studio QA)

1. Place at least one item, press **SELL** (it turns into **UNLIST**).
2. After ~15 s a buyer offer appears on the right: accept, decline or
   counter (+10/+20/+30 %). A rejected counter costs one patience.
3. Accepting removes the placed furniture and credits the coins; unplaced
   inventory is kept. Placement is locked while listed (ADR-0010).

## F4 apartment placement (Studio QA)

Each player gets an apartment plot (floor, baseboards, walls, doorway) and spawns on its porch. Open `build/FlipMyApartment.rbxlx`, press Play, roll a few items, then:

1. **INVENTORY** → tap a card: a ghost follows the pointer, snapped to the grid, **green** where valid and **red** where not (the reason appears on the bar).
2. **R** / **ROTATE** turns it 90°; click / **PLACE** places it; **Esc** / **CANCEL** stops. The doorway strip by the door always stays free.
3. Click a placed item: **MOVE** picks it up again (same item), **STORE** returns it to the inventory.
4. **ROOM** switches to an overhead room camera (Q/E or the arrows to turn, wheel/pinch to zoom).
5. The top bar shows `ROOM placed/capacity · floor %`. Placement stops at the slot cap (8 at start) or at 65% floor.
6. Two players (Test → Clients and Servers → 2): each has their own plot and cannot edit the other's.

## F3 roll + inventory (Studio QA)

Profiles are **ephemeral test data until F6**: nothing is saved, and the HUD shows "TEST PROFILE · NOT SAVED". In Studio, a profile starts with `debug.studioEphemeralStartCoins` (3100, one full pity window); live servers use `currency.startCoins` (ADR-0007).

1. Build the main place (PowerShell, repository root):

```powershell
New-Item -ItemType Directory -Force build | Out-Null; rojo build default.project.json -o build/FlipMyApartment.rbxlx
```

2. Open `build/FlipMyApartment.rbxlx` and press Play. Expected server log: `[Boot] Gameplay services ready (F3: roll + inventory, EPHEMERAL profiles)`.
3. Press **ROLL**: the reveal shows the 3D item, its rarity and the pity tag if applicable; coins drop by 60 and the item appears in **INVENTORY**. **ODDS** shows the published odds.
4. Pity: roll until the counter reaches "EPIC+ GUARANTEED NEXT"; the next roll must be Epic or Legendary.
5. Two players: Test tab → Clients and Servers → 2 players → Start. Each player's coins and inventory must stay independent.

## Blender furniture models (ADR-0008)

All 30 items are also built as meshes by Python scripts run in Blender 4.5 headless. One slot = one future Roblox MeshPart with config-driven Color and Material.

```bash
"/c/Program Files/Blender Foundation/Blender 4.5/blender.exe" -b --factory-startup -P tools/blender/build.py
```

```bash
"/c/Program Files/Blender Foundation/Blender 4.5/blender.exe" -b --factory-startup -P tools/blender/lineup.py
```

`build.py` writes `build/blender/<id>.fbx`, `<id>.json` (slots, triangles, bounds) and `previews/<id>.png`, and fails if an item breaks the bounds, floor or triangle budget. `lineup.py` renders the 6 × 5 review images. Review copies are in `docs/reports/blender-art/`. The imported meshes live in `assets/FurnitureMeshes.rbxm` (mapped to `ReplicatedStorage.FurnitureMeshes`) and are used at runtime; the Part builders are the fallback. After changing a model: rebuild in Blender, run `lune run tools/gen_mesh_slots.luau`, re-import the changed FBX in Studio and re-save the `.rbxm`.

## F2 showroom (visual review)

The showroom builds all 30 furniture models in a 6 × 5 grid (rows = styles, columns = categories) with labels. It runs **only in Studio** and only in the place built from `showroom.project.json`. The live place never enables it (ADR-0005).

1. Build the showroom place from the repository root (PowerShell):

```powershell
New-Item -ItemType Directory -Force build | Out-Null; rojo build showroom.project.json -o build/Showroom.rbxlx
```

2. Open `build/Showroom.rbxlx` in Studio and press Play. The grid stands in front of the spawn point.
3. Press F9 → Log → Server. Expect `[Showroom] Built 30 items ... 0 QA failures`, followed by one inspection line per item.
4. Capture the review images listed in `docs/16-ART-REVIEW-RUBRIC.md` §5.

To regenerate the builder QA table without Studio:

```bash
lune run tools/inspect_furniture.luau
```

## Specification checks

```bash
python tools/validate_spec.py
```

This tests **design data consistency** (30 unique IDs, 6x5 matrix, rarity coverage, config limits, profile budgets etc.). It does **not** prove the game works; after F1, the team will run the actual Rojo/Luau toolchain and Studio acceptance tests.

## Design assumptions requiring no question for F1

- Furniture is consumed on a completed apartment sale, preventing infinite resale.
- Only the listed apartment is active; apartment tiers unlock larger footprints.
- All generated furniture obtains a unique **instance UID**, distinct from its immutable catalog ID.
- Buyer taste affects bid via count-based style affinity, not rarity alone.
- All baseline balance numbers are **initial design hypotheses**, not validated live-game tuning.

## Primary references

See `docs/14-REFERENCE-SOURCES.md` for official Roblox/Rojo/ProfileStore links and points to verify against installed versions. No repository has been modified on GitHub by this package.
