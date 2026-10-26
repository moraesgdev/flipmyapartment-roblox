# ADR-0007 — F3 protocol additions, ephemeral QA coins and server test harness

- **Status:** Accepted (Studio multiplayer run pending)
- **Date:** 2026-10-26
- **Affected phases:** F3 onward

## Context

F3 implements the first server-authoritative command (`ROLL`). Building it raised four needs that the spec implies but does not define:

1. **State fetch.** `docs/03` §5 says that after an RPC timeout the client "may fetch current state" and must not resend, and that `STALE_STATE` returns a refresh payload. The frozen registry has ten mutating commands and no read. The client also needs its initial state, and the join-time push can fire before the client script connects.
2. **Manual pity QA.** The pity guarantee needs 50 rolls (3,000 coins), but a fresh profile has 250.
3. **Server tests.** Server modules live in `ServerScriptService` and need `ReplicatedStorage.Shared`. Relative string requires cannot cross services, so the server must use Instance requires, which Lune cannot resolve.
4. **Strict typing.** luau-lsp 1.70.1 widens string-literal unions (`Rarity`, `CommandName`, `ResultCode`) to `string` when they are bound to unannotated locals.

## Options

1. For the state fetch: a RemoteFunction (yields, and a malicious client can stall it), a periodic server push (bandwidth, still racy) or **one read-only `SYNC` command on the same pipeline**.
2. For pity QA: a dev command or remote to grant coins (an exploit surface), **a larger starting balance for Studio ephemeral profiles only**, or nothing (pity untestable by hand).
3. For server tests: string requires (impossible across services), pure DI with no requires (loses type imports) or **Instance requires plus a virtual DataModel in the Lune loader**.

## Decision

- Add `SYNC` (no payload, read-only, rate-limited by `remoteLimits.syncPerSecond`). It returns a full sanitized `ClientSnapshot` and skips the revision check, because it never mutates. Every other command must carry the current `stateRevision`; a mismatch returns `STALE_STATE` with the snapshot.
- Acks carry a small `StateSummary`. The full snapshot (with inventory) is sent only on join, `SYNC` and `STALE_STATE`. If the client's inventory count disagrees with the summary, the client SYNCs.
- `debug.studioEphemeralStartCoins = 3100` applies only when `RunService:IsStudio()` and only to pre-F6 ephemeral profiles. Live servers use `currency.startCoins`. There is no coin-granting remote.
- `tests/support/RobloxLoader.luau` emulates `game:GetService("ReplicatedStorage").Shared` → `src/shared`, `ServerScriptService.GameServer` → `src/server`, `script.Parent`, `WaitForChild` and `FindFirstChild`. Any other service errors on purpose, so live-state access is caught by tests.
- Singleton-union locals are annotated explicitly (for example `local rarity: Types.Rarity = …`).

## Consequences

- The command set is now 11 (10 + `SYNC`); `NetworkProtocol` and tests reflect it. `SYNC` cannot change state, so replaying it is harmless and is also deduplicated and rate-limited.
- Server services (`DataService`, `EconomyService`, `RollService`, `CommandRouter`) and their protocol run under Lune with seeded RNG and a fake clock. The Roblox-bound `RemoteGateway` and the client UI stay untested headless and need Studio.
- The Studio coin boost must be removed or kept Studio-only when F6 introduces durable profiles; ProfileStore Mock data must never inherit it silently.

## Rollback / reversibility

Remove `SYNC` and fall back to the join push (accepting the race). Set `studioEphemeralStartCoins` to `startCoins`. The loader shim is test-only.

## Verification / acceptance

`lune run tests/run.luau` (62 tests): a `SYNC` snapshot has exactly the documented keys, stale revisions are refused with a snapshot, 10 replays debit once, a cooldown spam yields one roll, 12 forged packet shapes are rejected without state change, and players are isolated.
