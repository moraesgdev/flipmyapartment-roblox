# 03 — Remote Protocol, Trust Boundaries & Threat Model

## 1. Trust model

**All client input is adversarial** even if the UI normally sends valid values. Luau clients can be modified; users can call remotes directly with forged or replayed parameters. Only the server knows true currency, inventory ownership, listing revision, buyer selection, current offer, roll result and upgrade prices. Even server-created Instances replicated to clients should not be used as authoritative proofs sent back by the client.

Security must cover **authorization + validation + idempotency + rate limiting + load/session safety**. Roblox's built-in network throttling is not a game-specific anti-exploit control.

## 2. Network envelope

A single stable `RemoteEvent` command gateway is the default (or multiple well-defined RemoteEvents, but one protocol contract). A player is derived from `OnServerEvent(player, ...)` by Roblox and **not supplied in the payload**. Recommended request shape:

```luau
export type ClientCommand = {
    requestId: string, -- length <= GameConfig.remoteLimits.maxRequestIdLength
    command: string,
    stateRevision: number,
    payload: { [string]: unknown },
}

export type ServerAck = {
    requestId: string,
    ok: boolean,
    code: string, -- stable error enum
    stateRevision: number,
    snapshot: { [string]: unknown }?, -- sanitized state only
}
```

Use serialized primitive fields and bounded tables, not Instances or arbitrary `CFrame` from a client. Reject unknown keys rather than silently trusting extra fields. No nested recursive table input beyond documented small protocol objects. Check payload sizes/array lengths and reject `NaN`, `±infinity`, negative numbers and fractions where integers are required.

## 3. Command registry

| Command | Client payload | Server preconditions | Rate budget* |
|---|---|---|---:|
| `ROLL` | `{}` | active profile, funds, cooldown, inventory cap, no in-flight roll | 2/s |
| `PLACE` | `{itemUid, cellX, cellZ, quarterTurns}` | owns UID in inventory, EDITING, finite bounded integers, valid room footprint | 8/s |
| `REMOVE` | `{itemUid}` | owns placed UID, EDITING | 6/s |
| `LIST` | `{}` | has placed items, EDITING, no active listing | 1/s |
| `ACCEPT` | `{offerId}` | active offer + current revision, not expired, UID snapshot intact | 2/s |
| `DECLINE` | `{offerId}` | active offer + current revision | 2/s |
| `COUNTER` | `{offerId, amount}` | buyer patience, quote/budget bounds, same listing | 2/s |
| `BUY_UPGRADE` | `{upgradeId}` | upgrade enum, level cap, funds, active profile | 2/s |
| `BUY_APARTMENT_TIER` | `{tier}` | valid next tier, funds and safe edit state | 2/s |
| `SET_AUTO_ROLL` | `{enabled}` | boolean and unlocked state | 1/s |
| `SYNC` | `{}` | read-only; returns the sanitized snapshot; no revision check (ADR-0007) | 1/s |

* Per player in `GameConfig`. Tokens/intervals are implementation details; budgets are design caps not a substitute for game cooldown.

**No remote** accepts raw `coins`, `rarity`, `baseValue`, `offer`, `customerBudget`, `playerUserId`, `owner`, `CFrame`, arbitrary apartment ID, or new `itemUid` generator input.

## 4. Example refusal paths

- `ROLL` repeated 100x during cooldown -> only a single valid debit/draw; later commands fail `COOLDOWN` or `RATE_LIMIT`.
- `PLACE` with another user's UID -> `NOT_OWNER`, no world mutation.
- `PLACE` with nonfinite `cellX`, fractional rotation, walls/door blockers, or an occupied cell -> `INVALID_POSITION`/`OCCUPIED`, no UID transfer.
- `ACCEPT` same offer twice -> one settlement; second reply `STALE_STATE`/`DUPLICATE_REQUEST`.
- `COUNTER` with `amount = 2^53`, negative, or budget-exceeding -> `INVALID_AMOUNT`, no patience consumption.
- `BUY_UPGRADE` while profile missing/lost session lock -> `PROFILE_NOT_READY`, no transaction.
- Concurrent `REMOVE` and `ACCEPT` with a stale revision -> only one state transition wins.

## 5. Idempotency and race control

Maintain a short-lived per-player `requestId -> outcome` cache for accepted commands (bounded capacity), combined with a domain-level one-time offer/listing revision guard. A cache alone is insufficient because malicious users can send a new requestId; authoritative state transitions are the final defense. Do not yield between validating ownership, marking UID consumed and crediting funds. If an operation requires async data, gather it **before** entering the economic mutation, then revalidate `IsActive` and revision.

The server publishes `stateRevision` and a sanitized snapshot when a command commits. A client packet referencing an outdated revision returns `STALE_STATE` + refresh payload. An RPC timeout does not imply a failed transaction; client may fetch current state, not blindly re-send a payment. Command results are not client-computed.

## 6. Token buckets and disconnect cleanup

Implement rate limit per player and per command category; use monotonic server time from an injected clock. Limit burst and sustained rate, plus independent cooldown for RNG. Clear per-player request cache, listeners, timers and the server-side furniture collection when session ends. Do not let a retained closure keep strong references to disconnected players.

## 7. Threat matrix

| Threat | Impact | Mitigation | Proof |
|---|---|---|---|
| Roll spam / forged rarity | free legendary and currency abuse | server-only RNG, cooldown, transactional debit | automated repeat/spam and pity tests |
| Item UID spoof / replay | duplicate inventory and placement | UID ownership, one-state invariant, command idempotency | cross-player replay test |
| Re-listing/accept race | multiple coin credits | listing revision + consumed marker + no-yield sale | 2 accepts from one/two simulated clients |
| Position forgery | clipping/overlap/infinite furnishing | integer grid, reserved cells and ownership | property-based coordinate fuzzing |
| Fake customer or amount | extreme payout | server-selected buyer, recompute price and budget cap | forged money payload tests |
| Profile session lost | coin/item rollback/dupe | ProfileStore exclusive session, no writes after loss | 2-server handoff test |
| DataStore outage | progress loss or ghost account | loading denial, no fallback blank profile, retry/backoff | mock outage + recovery test |
| CPU/part spam | server lag | part budgets, caps, remote budget and caches | stress test with many avatars/apartments |

## 8. Safe responses and privacy

Return stable generic error messages to players; log precise server reasons only in trusted diagnostic sinks. Never expose full save blobs, internal session tokens or other player IDs in remote snapshots. Reject anomalous data without punitive permanent action in the MVP; do not invent a ban/anti-cheat service outside scope.
