# 15 — Engineering Implementation Blueprint (non-executable reference)

> This document is a **design and API sketch**. It does not claim that gameplay modules already exist. Implement only in the authorized phase, with strict types and tests.

## 1. Explicit initial composition root

Use `Main.server.luau` as the composition root, responsible only for constructing dependencies and connecting lifecycle. Construct `GameConfig`/catalog validations before taking user requests. Services receive clearly documented adapter objects instead of reading each other's globals. Control boot order; no `task.wait(1)` as a substitute for readiness.

```text
Config + Catalogs
      |
      v
  DataAdapter ---> DataService ---> EconomyService
                                     ^          ^
                                     |          |
                                RollService  CustomerService
                                               |
                                         ApartmentService
                                                   ^
                                                   |
                                      RemoteGateway + validators
```

Dependency arrows are schematic; prefer explicit service interfaces over circular `require`. `CustomerService` can call `ApartmentService.GetListingSnapshot()` and `EconomyService.TrySettleSale()`. `EconomyService` receives transaction data and callbacks to perform safe state changes without importing CustomerService. Ensure one ownership boundary is responsible for clearing listing content.

## 2. Thin packet-handler protocol

Recommended wrapper shape:

```luau
--!strict
export type CommandContext = {
    userId: number,
    requestId: string,
    stateRevision: number,
    receivedAtSeconds: number,
}

export type CommandResult = {
    ok: boolean,
    code: string,
    stateRevision: number,
}
```

Every command handler follows:

```text
1. Read Roblox-supplied `player` from OnServerEvent; never a caller-specified ID.
2. Reject wrong packet shape / suspicious nested payload / invalid request ID.
3. Apply per-player rate limit and per-command in-flight limit.
4. Fetch active profile and verify profile owner + current revision.
5. Validate enum, bounds, UID ownership and current state.
6. Enter non-yield domain mutation (or explicitly gather async data beforehand).
7. Record request id/outcome, bump revision once, publish sanitized snapshot.
8. On any failure: return code, never silently partially mutate profile.
```

**Response:** always bound to `requestId`. The client must render only the accepted server snapshot and should not infer success from no response. Rate-limited clients may receive compact error replies; avoid sending huge full snapshots repeatedly.

## 3. Money transaction API

Model money mutation as one place, with **cause** attached for diagnostics:

```text
EconomyService.TryDebit(playerSession, amount, reason, requestContext)
EconomyService.TryPurchaseUpgrade(playerSession, upgradeId, requestContext)
EconomyService.TrySettleSale(playerSession, listingId, offerId, amountFromServer, requestContext)
```

Each operation should return a typed discriminated union `{ok=true, revision=..., receiptId=...}` or `{ok=false, code=...}`. `TrySettleSale` must not accept amount from a client. It receives a trusted offer object from CustomerService that was previously stored on the server and validated for the current listing revision.

**Atomicity:** a service first computes a proposed state delta from validated data, then applies the delta synchronously without yielding or external API calls. Avoid `DataStoreService` operations inside this critical section. If error-prone serialization or geometry validation must happen, do it first. Do not mutate profile state before every precondition is known to be valid.

## 4. RollService algorithm with injected randomness

```text
TryRoll(session, request):
  assert session READY and profile still active
  assert request revision current / request id unseen
  assert funds >= rollCost / cooldown expired / inventory capacity remains
  draw rarity according to pity condition and normalized weights
  choose catalogId uniformly from that rarity's matching IDs
  generate unique itemUid on server; ensure not already owned
  build proposed profile update: coins -= rollCost, inventory += UID,
      pity = 0 if rarity Epic+ else prior + 1
  apply the update once; start cooldown; return item summary + revision
```

This algorithm is not a substitute for coded tests. The exact ordering makes insufficient funds/cooldown incapable of advancing pity. Generate `Random` only on the server in gameplay. In deterministic tests, inject `NextNumber`/`NextInteger` with a controlled seed.

## 5. Integer grid placement

A placement payload is `(itemUid, cellX, cellZ, quarterTurns)`. Read category dimensions, `studsPerMeter` and `gridSizeStuds` from config. Inflate width/depth with `safetyMarginStuds`, convert to integer cell footprints using `ceil`. Swap width/depth for odd quarterTurns. Reject any footprint cell outside usable room grid or inside reserved entrance/walls or another furniture footprint. Recompute position and orientation CFrame **on server** from integer grid and floor origin.

Do not query all world Parts on every frame. Local preview may raycast to the room and display a ghost model, but server owns a deterministic grid map. A `GetPartBoundsInBox` optional secondary verification cannot replace server-reserved grid cells or authorize client CFrame input. On acceptance, move UID from `inventory` to `placed` in the same state mutation. On removal, reverse this with the **same UID**.

## 6. Listing snapshot / buyer contract

`ApartmentService.TryList`: in `EDITING`, `placedCount > 0`, capture `(listingId, apartmentRevision, sorted placedUIDs, sumBase, occupiedCellCount, style histogram, room usableCellCount)` as server-only immutable snapshot, then transition to LISTED. Disable move/remove until listing concludes; inventory rolls may continue without affecting the frozen listing.

`CustomerService`: schedule candidate buyer after configured interval; if Magnate timer pending, serve that event according to phase contract; create a unique `offerId`, buyer budget and quote. Save offer on server; send sanitized fields to client. On DECLINE or timeout, transition back to LISTED. On COUNTER, validate range/budget/patience and use server RNG; on ACCEPT, call one EconomyService settlement that consumes `placedUIDs` and pays coins exactly once.

**No race:** on acceptance hold an in-flight sale guard and require current `listingId`, `offerId` and revision; atomically update `profile` and close listing. Two accept packets in the same scheduler tick cannot both succeed. Clear inactive offers after successful sale to avoid ghost purchases.

## 7. Buyer timer and RNG safety

For Magnate interarrival draw `u` from injected `Random:NextNumber()` and clamp away from zero/one with `GameConfig.rarity.randomUnitEpsilon`, then calculate `deltaSeconds = -1800 * log(u)` using the configured mean. Decrement remaining time only while the user's session is active and not paused for load/disconnect; at zero, make **one** pending visit. After serving, redraw; retain no queue of multiple accumulated visits.

Persist `remainingActiveSeconds` and `pendingVisit`, not absolute device time: a simple reconnect cannot accelerate the rare customer. As a balancing metric distinguish `eligibleArrivalAt` from `actualOfferDisplayedAt` if no listing was active at arrival.

## 8. UI state projection

Separate server state from local visuals. UI components receive normalized immutable projections:

```text
PlayerSnapshot -> InventoryGrid / Wallet / UpgradePanel / ApartmentCapacity
CurrentOfferSnapshot -> BuyerCard / NegotiationPanel
ClientSelection -> PlacementGhost / CameraController
PendingRequest -> disabled buttons / retry guidance / animation
```

If a pending request times out, query/reconcile with server state before sending another economic command. Never create a local inventory item as a permanent result of a roll animation before the server ack.

## 9. Profile adapter and testability

Define a `PlayerProfileRepository` / `DataService` adapter that supports `Load`, `GetActive`, `Mutate`, `Release`, and `SessionEnded`. F1–F5 can use an **explicit ephemeral in-memory fake** behind the same interface; F6 replaces it with pinned ProfileStore. The fake must be opt-in Studio/test mode and must not be mistaken for durability. Pure domain methods should accept plain Luau data, clocks and RNG, not Roblox `Player` objects.

## 10. Explicit error handling matrix

| Source | Code | Behavior |
|---|---|---|
| load/session | `PROFILE_NOT_READY` | reject, block gameplay until healthy |
| packet | `INVALID_PAYLOAD` | no mutation; do not crash server |
| abuse | `RATE_LIMIT` | throttle; do not reveal internal counters |
| economy | `INSUFFICIENT_FUNDS` | no debit, no pity advancement |
| cooldown | `COOLDOWN` | no roll/pity/UID |
| inventory | `INVENTORY_FULL` | auto-roll stops; manual roll declined |
| apartment | `OCCUPIED`/`INVALID_POSITION` | preserve UID inventory/placed state |
| state/version | `STALE_STATE` | send latest revision/authorized snapshot |
| listing | `OFFER_EXPIRED` | no credit; schedule next buyer |
| purchase | `CAP_REACHED` | no debit; update displayed max level |
| unknown | `SERVER_ERROR` | log safe structured diagnostic, no partial transaction |

No generic `pcall` wrapping a half-mutated profile as the primary transactional strategy. Construct safe state deltas and validate first.
