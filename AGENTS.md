# Agent Contract — Flip My Apartment

**Canonical instructions for all coding agents.** `PROMPT_MESTRE.md` controls interactive phase handoff; the docs and seed files are authoritative product/technical references. Read `PROMPT_MESTRE.md` before changing code.

## Working rules

- Implement exactly **one authorized phase**. Phase 2 requires explicit visual approval before F3.
- Mandatory `--!strict` Luau; English code names/comments; documentation/handoff can be Portuguese.
- Treat all client packets as hostile. All economic state changes happen server-side and cannot yield mid-transaction.
- Place all numeric balancing parameters in `src/shared/GameConfig.luau`. `data/game-config.seed.json` is the initial design baseline, not runtime config. `FurnitureCatalog` and `CustomerProfiles` resolve numeric values by keys from `GameConfig`.
- Do not introduce silent defaults on user data, guessed furniture IDs or uncapped RNG probabilities. Validate schema and version at every boundary.
- Inject RNG/clock in pure domain operations for reproducible testing. Do not use client RNG for server outcomes.
- Do not report success based only on writing code. Build, test and Studio QA are separate evidence classes.
- Preserve files outside the current phase; don't delete unknown user content.
- For major architectural changes, add ADR in `docs/adr/` before or during the change.

## Required report artifacts per phase

1. Exactly five-line plan before implementation.
2. Changed files, behavior summary, instructions to reproduce in Studio.
3. Checks actually run with status and output excerpts (not fabricated logs).
4. PASS / FAIL / NOT RUN / BLOCKED against acceptance criteria.
5. Visual review evidence when relevant; unanswered risks; explicit stop before next phase.

## Security red flags — block the PR

- Client can submit coin value, price, rarity result, arbitrary `CFrame`, buyer budget or sale settlement.
- Server trusts a client inventory count, customer ID, apartment ID or user ID without ownership validation.
- Duplicate remote calls can pay twice or place the same inventory instance twice.
- Save routines overwrite sessions, depend on a data-store request for every click, or use live production keys during Studio QA.
- Client/UI effects conceal a missing server-side state transition.

## Evidence hierarchy

Source read < static analysis < local build < automated deterministic tests < Roblox Studio integration/multiplayer run < user-approved visual QA. **Each layer proves only itself.** No tests run = NOT RUN, not PASS.

## Tooling and references

- `rojo` for source synchronization/build, `stylua` and `selene` for style/lint, `luau-lsp` or Studio strict type checks when available.
- Official Roblox Creator Hub, Rojo project specification and the pinned ProfileStore source are preferred over secondary tutorials.
- Never invent a tool version, installed package, build result, screenshot or commit.
