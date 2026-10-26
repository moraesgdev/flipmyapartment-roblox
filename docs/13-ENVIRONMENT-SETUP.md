# 13 — Environment, Rojo & Roblox Studio Runbook

## 1. Prerequisites

- Roblox Studio (current compatible release) and access to a **test place** in an unpublished/staging experience.
- Rojo v7 CLI and matching Roblox Studio Rojo plugin.
- Git; optional tooling manager for pinning Rojo, StyLua, Selene and Luau-LSP versions.
- Python 3 to validate the **design specification**; Python is not part of Roblox runtime.

**Do not assume tools or Studio are installed in an AI agent sandbox.** Verify `rojo --version`, `stylua --version`, `selene --version` and the actual Roblox Studio plugin availability. Record their outputs.

## 2. Open the project

1. Check out or extract this repository.
2. Run `python tools/validate_spec.py` to check docs data seeds.
3. Open the folder in your editor. The pre-F1 `src/` directories are placeholders: no runnable game services exist yet.
4. Create/open a Roblox Studio test place, insert Rojo Studio plugin if not already installed.
5. Once F1 creates gameplay/module files, run from the repository root:

```bash
rojo serve default.project.json
```

6. Connect Rojo Studio plugin to that local server; inspect resulting `ReplicatedStorage.Shared`, `ServerScriptService.GameServer` and `StarterPlayer.StarterPlayerScripts.GameClient` trees. Confirm paths before running.
7. For an offline place artifact when Rojo is present:

```bash
mkdir -p build
rojo build default.project.json -o build/FlipMyApartment.rbxlx
```

Open resulting `.rbxlx` in Studio. Building this artifact does not simulate a server/client join. The F1 implementation should document the exact verified workflow and platform behavior if tooling changes.

## 3. Phase F2 showroom run

1. Ensure F2 builder registry and `ShowroomGenerator` exist and have passed source tests.
2. In a local Studio-only preview configuration set `GameConfig.debug.showroomEnabled = true`; never commit it enabled for public publishing.
3. Start Play or run an explicit Studio-only preview command as implemented; inspect `Workspace.Showroom` for **exactly 30 child Models** and names/labels.
4. Capture one all-items image plus six rows and record part counts. Verify after a second generation invocation that the prior showroom is removed rather than duplicated.
5. Turn showroom flag off again after review. No DataStore calls during showroom generation.

## 4. Roblox Studio verification by later phase

- **F3:** in Studio Play, send one roll; inspect `ServerScriptService` logs and verify coin debit/unique inventory UID; run 2-player test and confirm isolation.
- **F4:** validate wall-blocked placements, four rotations, inventory return, touch placement and full slots.
- **F5:** trigger listing and offers using test-only clock hooks; check refusal/accept/expiry, Magnate multiplier and transaction ledger.
- **F6:** first use ProfileStore Mock in Studio; then use separate published staging experience to test real DataStore round trip and session locking. Never test against production keys.

## 5. Troubleshooting

| Symptom | Likely category | Next evidence step |
|---|---|---|
| No Rojo connection | CLI/plugin mismatch, wrong port | capture versions, CLI logs and Studio plugin connection status |
| Required module not found | tree path/casing mismatch | inspect actual Studio Explorer tree and Rojo project mapping |
| `--!strict` errors | inferred unknown/nullable values, incorrect exports | save exact Luau diagnostic, fix type contract, rerun |
| Furniture half below floor | bad root pivot | inspect `GetPivot`, `GetBoundingBox` and nominal Y bounds |
| Collisions fail with 90° | footprint not swapped | print grid cell footprint at all quarterTurns |
| DataStore disabled in Studio | expected safe default | use Mock, not production API toggle |
| Profile cannot load | session lock or DataStore error | capture library-level code, do not create empty replacement |
| Buyer quote changes on repeated render | RNG called from client/render path | log server-created offer ID and immutable amount |
| Visual screenshot differs from output | external render or outdated project | capture current Studio hierarchy, timestamp and actual viewport |

## 6. Verification status of this package

This artifact only provides **reference documents, baseline seed JSON, a Rojo mapping skeleton and a Python design validator**. No Luau game implementation or Roblox Studio runtime check has been performed by preparing this package. This separation of evidence must remain visible in all later reports.
