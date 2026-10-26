# 01 — System Architecture & Dependency Contracts

## 1. Runtime boundaries

```mermaid
flowchart LR
  subgraph C[Client: input + presentation]
    UI[UIController]
    P[PlacementController]
    CAM[CameraController]
    RF[Local furniture preview]
  end
  subgraph S[Server: authority]
    G[RemoteGateway + RateLimiter]
    R[RollService]
    A[ApartmentService]
    B[CustomerService]
    E[EconomyService]
    D[DataService]
  end
  subgraph X[Shared: read-only contracts]
    T[Types + Data Catalogs]
    V[FurnitureFactory + Builders]
    CFG[GameConfig]
  end
  UI --> G
  P --> G
  CAM --> P
  RF --> V
  G --> R
  G --> A
  G --> B
  G --> E
  R --> E
  R --> D
  A --> D
  B --> A
  B --> E
  E --> D
  R --> CFG
  B --> CFG
  A --> CFG
  T --> CFG
  V --> T
```

Arrows indicate logical calls/dependencies, **not permission** to mutate data anywhere. Only `DataService` owns profile lifecycle and access; only `EconomyService` settles money. Avoid a dependency cycle: `CustomerService` calls an economy transaction boundary, but `EconomyService` never imports `CustomerService`.

## 2. Rojo layout at end of F6 (target, not existing code)

```text
src/
  server/
    Main.server.luau
    Services/
      DataService.luau
      EconomyService.luau
      RollService.luau
      ApartmentService.luau
      CustomerService.luau
    Network/
      RemoteGateway.luau
      RateLimiter.luau
      ProtocolValidator.luau
    Domain/
      RarityMath.luau
      OfferMath.luau
      OccupancyGrid.luau
      NegotiationMath.luau
    ShowroomPreview.server.luau       # gated to Studio + opt-in
  client/
    Main.client.luau
    Controllers/
      UIController.luau
      RollController.luau
      InventoryController.luau
      PlacementController.luau
      CameraController.luau
      NegotiationController.luau
    Components/
      RollReveal.luau
      BuyerOffer.luau
      InventoryGrid.luau
  shared/
    GameConfig.luau
    FurnitureCatalog.luau
    CustomerProfiles.luau
    Types.luau
    NetworkProtocol.luau
    Visual/
      FurnitureFactory.luau
      PrimitiveFactory.luau
      RarityVfx.luau
      ShowroomGenerator.luau
      Builders/                    # 30 dedicated item builders
```

The specific file split is illustrative; adding *infrastructure* modules is permitted when justified. `default.project.json` maps each of the three `src/` folders into the correct Roblox services. The `.gitkeep` files are only placeholders prior to Phase 1.

## 3. Services: explicit responsibilities

| Service | Owns | Public operations (conceptual) | Must not do |
|---|---|---|---|
| DataService | live session + persisted schema | `Load`, `GetActiveProfile`, `Mutate`, `Release` | compute game economy or directly expose profile to client |
| EconomyService | money ledger and transactional constraints | `TryDebit`, `TryPurchaseUpgrade`, `TrySettleSale` | trust client price or yield halfway through settlement |
| RollService | server RNG, pity, roll cooldown, item issuance | `TryRoll`, `SetAutoRollEnabled` | grant item without debit or use client RNG |
| ApartmentService | occupancy grid, placed inventory, listing snapshot, tier | `TryPlace`, `TryRemove`, `TryList`, `ConsumeListedContents` | credit coins or accept arbitrary CFrame |
| CustomerService | schedule, offer, budget, negotiation, expiry | `StartOrResumeListing`, `TryDecline`, `TryCounter`, `TryAccept` | settle money without EconomyService |
| RemoteGateway | packet shape, auth context, rate limit, response | `Dispatch`, `Reject`, `PublishState` | decide final prices or retain authoritative balances |

**Principle:** define APIs as typed requests/results with stable error codes. UI must not infer that a remote's lack of error means success. Every economic command produces a server-generated authoritative acknowledgement and revision.

## 4. Lifecycle and boot order

1. Boot config and catalog validation; fail startup loudly if invalid (no silent fallback to missing prices).
2. Create server-side network instances and attach validation handlers, initially in `NOT_READY` state.
3. Construct `DataService` and domain services with explicit dependencies; register shutdown handling.
4. On join, load and reconcile a profile with session lock; attach `PlayerRemoving` and session-end callbacks.
5. Publish a sanitized, versioned snapshot to the client; then mark that player `READY`.
6. Process commands sequentially **per player** when the operation affects a shared profile; use per-player in-flight guard and non-yielding domain mutation after any external fetch.
7. On disconnect/shutdown, stop scheduling, invalidate active offers, end profile session; duplicate release attempts must be harmless.

**Failure policy:** no profile = no economy operations. A server error leaves the player safe with a recoverable message (or a kick if session ownership is lost). Never create a new blank profile after an unexplained load failure.

## 5. Domain models and states

```text
PlayerSession: LOADING -> READY -> CLOSING -> CLOSED
Apartment: EDITING -> LISTED -> OFFER_ACTIVE -> SOLD -> EDITING
                                  |            |
                                  | declined   | expired
                                  +-- LISTED <--+
Offer: PENDING -> ACCEPTED | DECLINED | EXPIRED | BUYER_LEFT
AutoRoll: OFF -> ON -> OFF (funds, inventory cap, leaving, manual toggle)
```

- State transitions use monotonic `stateRevision`. A request against an old revision fails with `STALE_STATE`, not a blind last-write-wins overwrite.
- A listing stores an immutable snapshot of placed UID list, calculated base value and apartment revision. A later place/remove request fails until listing closes.
- A furniture UID belongs to exactly one of `inventory`, `placed`, or `consumed`; never two simultaneously.
- Duplicate sale requests for an already completed listing return a harmless stale/duplicate response; zero additional coins.

## 6. Asset and data creation

- The shared visual factory maps `catalogId -> Builder` and outputs a `Model` for server world placement **and** client-only viewport preview. Data values are never mutated by visual code.
- `FurnitureFactory.Build(catalogId, options): Model` uses scoped default options; `PrimaryPart` and pivot at floor contact; builders run on either server or client but do not issue network events.
- `GameConfig` contains all economics and numerical visual tuning. `FurnitureCatalog` resolves `baseValue = GameConfig.FurnitureBaseValues[id]` during initialization. `CustomerProfiles` resolves budgets/patience from `GameConfig.customers.settingsById`.
- `RarityMath`, `OfferMath`, `OccupancyGrid` are pure/side-effect free: inputs + injected RNG/clock -> deterministic outputs; they cannot write `DataStoreService` or create Roblox Instances.

## 7. Consistency and recovery

A sale is a single synchronous in-memory profile update guarded by `IsActive`, revision and listing version. It removes every listed UID and adds currency in one mutation, with a receipt used for safe response/idempotency. Auto-save later persists the whole profile snapshot as one version. On a crash before durable persistence, the old snapshot must be internally consistent (both furniture and coins return to previous state), not an inconsistent partial write.

A lock lost between network operations requires aborting further mutations; no stale session writes. Client UI must treat state snapshots from server as authoritative and reconcile optimistic placement previews without desynchronization.

## 8. Operability

Track structured server logs with event name, anonymous player identifier, phase, command ID, elapsed time and error code. Do not log full profiles or user-supplied dialogue. Use verbose debug only in Studio. Client cannot emit "success" metrics. Evidence for completion includes a file inventory, static analysis, deterministic test report, Studio runtime manual cases and screenshots.
