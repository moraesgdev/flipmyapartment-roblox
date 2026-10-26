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
