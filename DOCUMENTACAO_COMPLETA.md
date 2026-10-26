# Flip My Apartment — Complete Engineering Design Specification

> **Generated reference edition · 2026-10-26.** The authoritative, maintainable source is the modular files in this package. Do not edit this assembled copy directly. No playable Roblox experience is included; game runtime not tested.

## Table of contents

- 00 PRODUCT AND SCOPE
- 01 ARCHITECTURE
- 02 GAMEPLAY AND BALANCE
- 03 NETWORK AND SECURITY
- 04 PROCEDURAL ART AND SHOWROOM
- 05 PERSISTENCE
- 06 USER EXPERIENCE
- 07 PHASE GATES
- 08 QA AND EVIDENCE
- 09 WORKFLOW AND RELEASE
- 10 DECISIONS AND RISKS
- 11 DATA DICTIONARY
- 12 TRACEABILITY
- 13 ENVIRONMENT SETUP
- 14 REFERENCE SOURCES
- 15 IMPLEMENTATION BLUEPRINT
- 16 ART REVIEW RUBRIC
- 17 BALANCE SIMULATOR SPEC

---


<!-- SOURCE: docs/00-PRODUCT-AND-SCOPE.md -->

# 00 — Product Requirements Document (PRD)

**Product:** Flip My Apartment · **Status:** MVP requirements frozen · **Owner approval:** required at F2 visual gate · **Audience:** engineers, game designers, QA, AI coding agents.

## 1. Product promise

Most furniture RNG games reward only rarity. Here, the player learns that **the buyer matters**: a Rare piece can outperform a Legendary one in a carefully curated apartment when the customer values its style. The design should create a short loop with meaningful decisions without introducing a burdensome simulation.

**Core decision:** roll and place now, or save the furniture for a better style-matched apartment and buyer? **Core reward:** see an offer change because of design choices and negotiate the last few coins.

## 2. MVP pillars

1. **Readable RNG** — five tiers, visible odds, lucky upgrades and a verifiable pity guarantee.
2. **Tactile decoration** — fast grid placement, clear collision feedback, intentional 90° rotations, portable camera controls.
3. **Buyer taste** — six personalities with visible style identity; item rarity increases base value, style affinity changes the multiplier.
4. **Fair negotiation** — offers explain the style modifier and occupancy without divulging secure random state.
5. **Progression** — a legible reason to purchase luck, speed, auto-roll, placement slots, and larger floor plans.
6. **Premium-toy art** — crisp silhouettes, material contrast and polish; performance remains viable on mobile.

## 3. Target and accessibility assumptions

- Roblox desktop and mobile, single-player apartment per connected account; multiple players can occupy a server but **do not edit each other's apartments**.
- First session should teach roll → place → list → accept without an external tutorial or new quest system. Use contextual microcopy and disable invalid actions.
- Buttons have touch-friendly hit targets, short copy, contrast between rarities, and icons/color cues (not color alone).
- Gameplay numerics are baseline **hypotheses**, subject to telemetry and simulation after F6. No claim of optimized retention is made.

## 4. Happy path as state transition

| Step | Trigger | Server action | User-facing outcome |
|---|---|---|---|
| Join | `PlayerAdded` | load active profile or safe ephemeral test profile before F6 | display coins, inventory and available apartment |
| Roll | `RollRequest` | validate budget/cooldown/pity, debit, draw, issue UID | animated reveal with exact item identity |
| Place | `PlaceRequest` | verify UID ownership, snap/rotate, reserve grid cells | furniture appears in apartment |
| Adjust | `RemoveRequest` | remove placement and return **same UID** to inventory | preview returns to inventory |
| List | `ListRequest` | freeze placement revision and start listing | buyer queue appears, editing locked |
| Offer | scheduled server event | select buyer and compute quote | style, occupancy and amount shown |
| Negotiate | `CounterRequest` | validate range and patience; draw outcome | buyer accepts, continues, or leaves |
| Sell | `AcceptRequest` | atomic sale: clear placed UIDs and credit coins | receipt and progression remain |
| Upgrade | `UpgradeRequest` | debit and advance valid level/tier | new ability and price preview |

**Failure path:** if a command fails, no partial debit, furniture loss or silent client-side confirmation is allowed. UI explains the reason and refreshes the authoritative state.

## 5. Exact feature inventory

| System | In scope | Out of scope |
|---|---|---|
| RNG | weighted draws, luck, 50-roll pity, item issuance | duplicates compensation, pity shop, gacha purchases with Robux |
| Catalog | 30 fixed items, six styles, five categories, 5 rarities | user-generated items, skins, trading |
| Decoration | placement, rotation, remove/return, grid/blockers | freeform physics furniture, snapping to walls, multi-floor elevators |
| Apartment | one active apartment, tier upgrades, placement slot count | co-ownership, multiple active apartments, tenants |
| Buyer | 6 profiles, one Magnate, quotes and negotiation | player-to-player marketplace, AI dialogue generation |
| Upgrades | Luck, Roll Speed, Auto Roll, Placement Slots | prestige, pets, daily rewards, special events |
| Technical | strict Luau, Rojo, security, saving, tests | proprietary game backend or analytics SaaS |

## 6. Data/visual invariants

- Six styles **×** five categories = exactly thirty unique combinations; exactly one furniture ID per pair.
- Every furniture has a rarity, and all five rarities contain at least one real catalog candidate.
- All six buyer styles are represented, but the **Luxury**-specialist is deliberately rare as The Magnate. Luxury remains sellable to buyers with different tastes, but that is an intentional economy tension (risk tracked in `10-DECISIONS-AND-RISKS.md`).
- Initial apartment is editable unless it is listed; no editing during listing, negotiation or a sale transaction.
- Each inventory item has a unique instance UID, distinct from the immutable furniture `catalogId`.
- A sold apartment's furniture is consumed; the player retains upgrades and apartment size and receives an empty editable apartment to furnish again.
- A failed/declined offer cannot cause a negative balance or grant coins; an accepted sale can settle only once.
- Auto-roll never continues after insufficient coins, full inventory or invalid player session.

## 7. Success criteria, not invented KPIs

The MVP is technically ready when all six gates pass, basic exploit scenarios fail safely, all 30 items are visually approved in the showroom and a deterministic 60-minute simulation has been delivered with assumptions and variance. Product KPIs to monitor after launch (not fabricated targets): roll-to-place rate, listing-to-sale rate, median transaction value, 5-minute onboarding completion, median first upgrade time, and role of style affinity in accepted offers.

## 8. Explicit assumptions (tracked)

- No furniture compensation when selling: the whole placed set transfers to the NPC buyer.
- Player keeps unplaced inventory after selling.
- Buyer budgets are independent draws within configured bounds; offers are never larger than budget.
- Magnate is 3× **before** budget cap, not an unconditional guarantee of triple final payout.
- `PlacementSlots` = number of simultaneously placed furniture instances in the one active apartment.
- Apartment size upgrade changes floor bounds and preserves the player's safe state; any placed furniture needs deterministic reconciliation if an apartment template changes.
- No real-money purchasing in MVP.


---


<!-- SOURCE: docs/01-ARCHITECTURE.md -->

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


---


<!-- SOURCE: docs/02-GAMEPLAY-AND-BALANCE.md -->

# 02 — Gameplay Math, RNG, Pricing & Balance Contract

## 1. Configuration ownership

All **tunable numerical values** live in `GameConfig`. This includes probabilities, budgets, base furniture values, prices, luck, pity, dimensions/scale, upgrade prices, session timers, rates and placement limits. Runtime `FurnitureCatalog` includes `baseValue`, resolved by `GameConfig.furnitureBaseValues[id]`; runtime buyer profiles include budgets/patience, resolved by `GameConfig.customers.settingsById[id]`. Seed JSON names are design references; use consistent Luau casing during F1.

The values in `data/game-config.seed.json` are an explicit preliminary balance proposal. Every balance change is documented with an updated test/simulation result, not hidden in a component.

## 2. Roll algorithm: base rates, luck and pity

Base weight vector:

| Tier | Base weight | Rank |
|---|---:|---:|
| Common | 60 | 0 |
| Uncommon | 25 | 1 |
| Rare | 10 | 2 |
| Epic | 4 | 3 |
| Legendary | 1 | 4 |

For `luckLevel = L`, define `luckFactor = 1 + 0.10 × L`. Compute unnormalized `weight(r,L) = baseWeight(r) × luckFactor^(tierRank(r) × luckTierExponentStep)`, where default `luckTierExponentStep = 0.5`. Final probability `P(r,L) = weight(r,L) / sum(weight(*,L))`. **Base rates at L=0 must equal 60/25/10/4/1 exactly.** Luck +10% per level refers to the **luck factor**, not a promised flat 10 percentage-point increase in Legendary drops. Never multiply probability by 1.1 without renormalizing.

**Pity rule:** track `nonEpicStreak ∈ [0,49]` per player. On a valid roll, if `nonEpicStreak == 49`, sample **only Epic/Legendary** according to their current relative weights. Otherwise draw from all five tiers. On Epic/Legendary result, set streak to 0; else increment by 1. Therefore a player cannot complete 50 consecutive rolls without Epic+. On invalid/no-funds/cooldown roll, streak is unchanged. Persistent streak survives reconnection.

Once rarity is chosen, select uniformly among IDs of that rarity (or the current `GameConfig.rarity.catalogItemWeightDefault` if nonuniform weights are explicitly added after approval). The rarity distribution is independent of the number of catalog items per tier. Use a cryptographically unpredictable-enough server-side Roblox random source for gameplay; injected deterministic RNG is reserved for tests. Test seeds must never be selected by the client.

**Boundary tests:** exactly 49 unsuccessful Epic+ rolls → next valid roll guaranteed Epic+; early Epic resets pity; Legendary resets pity; 50th-roll no coins does not reset or advance; every tier is reachable; invalid probability/NaN config refuses startup.

## 3. Furniture value and ownership

`itemUid` is a unique per-instance string generated on the server for each roll. `catalogId` is immutable and references the entry in `FurnitureCatalog`. Two copies of `modern_sofa` must have distinct UIDs. Value is read from catalog/config at sale time or locked into the listing snapshot using a documented version, never submitted by the client. Purchased upgrades cannot transform an inventory item into another item.

A single item occupies one of three states:

```text
ISSUED_TO_INVENTORY -> PLACED -> RETURNED_TO_INVENTORY
                                  |
                                  +-> PLACED -> CONSUMED_BY_SALE
```

No duplicate UID, simultaneous inventory+placement, or sale without UID ownership.

## 4. Style affinity and occupancy

`affinity = matchingPlacedCount / totalPlacedCount`; zero items means listing is disallowed. Count each furniture instance once, regardless of its dimensions or rarity. Consequently, two matching furniture pieces and one mismatched piece yield `2/3`, including if the mismatched one is Legendary. This **count-based** choice is intentional per PRD; it is not weighted by item value.

Use integer grid cells so calculation and collisions are reproducible:

- Room floor grid = configured usable width × depth in studs, discretized with `gridSizeStuds`.
- Occupied cell set = union of non-overlapping furniture rectangular footprints, rounded up to whole cells and rotated on `0, 90, 180, 270` degrees.
- `occupancyRatio = occupiedCells / usableCells`, not item count / capacity.
- Reserved entrances or wall-blocked cells are excluded from `usableCells`, never sold as occupiable space.

Define the occupancy multiplier with these baselines:

```text
if x < idealFrom (0.12):
    factor = minimumFactor (0.55) +
             (1 - minimumFactor) * (x / idealFrom)
else if x <= idealTo (0.35):
    factor = 1.0
else if x <= maxRatio (0.65):
    factor = 1 - (1 - overcrowdedFactor (0.60)) *
             ((x - idealTo) / (maxRatio - idealTo))
else:
    invalid placement / listing; do not create an offer
```

This is continuous at both boundaries. Calculate exclusively on the server; UI may display a predicted percentage. **Design warning:** with only eight starting placement slots, some apartments might struggle to reach 12% floor occupancy; F6 simulation must quantify it, not assume a healthy economy.

## 5. Offers: one canonical formula

```text
styleMultiplier = 0.60 + 0.80 * affinity
preSpecialOffer = floor(
    sum(baseValue of each placed UID)
    * styleMultiplier
    * occupancyFactor
    * UniformReal(0.90, 1.10)
)
withSpecialOffer = preSpecialOffer * (3.0 if buyer.id == 'magnate' else 1.0)
buyerBudget = uniformInteger(budgetMin[buyer], budgetMax[buyer])
finalOffer = clamp(floor(withSpecialOffer), 0, buyerBudget)
```

The initial mathematical formula from the product brief is preserved; Magnate multiplier and customer budget are additional explicit post-formula rules. **No other hidden market modifiers.** Quote and budget must be server-generated and tied to listing revision/offer ID. A bid below a separately displayed floor valuation is still allowed if the customer dislikes the style; avoid implying guaranteed profit.

Example (without budget cap): base value `1,000`, style affinity `0.75`, occupancy `1.0`, RNG `1.0`: `(0.6 + 0.8 × 0.75) = 1.2` ⇒ offer `1,200`. If Magnate, `3,600`; if the budget is `3,000`, final offer is `3,000`.

## 6. Buyer appearance and patience

Five standard profiles should appear when listed, selected with equal default weight among nonrare buyers; one offer at a time with configured spacing and expiry. Do not repeatedly roll The Magnate on every listing/request — that makes him appear sooner when players spam the UI.

**Magnate schedule:** draw an exponential interarrival `delta = -meanSeconds × ln(U)` with `0 < U < 1`, `meanSeconds = 1800`. Countdown decreases only during **active player session time**. When the timer elapses without a listing, mark a single pending Magnate visit, then show it on the next eligible listing; do not stack duplicates. After the visit is consumed, draw the next interval and persist the remaining time/pending flag. A mean of 30 minutes is not the same as a guarantee after 30 minutes; tests must report observed averages across seeds.

Patience is the configured number of counteroffer attempts that a buyer is prepared to consider. On an unsuccessful counteroffer, decrement patience; when it reaches zero, the buyer leaves and the listing returns to waiting. If patience remains, the original quote remains available for acceptance until expiry. Decline causes that buyer to leave immediately. Expired offers cannot be accepted.

## 7. Counteroffer formula and idempotency

Valid counteroffer amount is an integer satisfying:

```text
initialOffer <= counterAmount <= min(budget, floor(initialOffer * maxCounterRatio))
P(accept counter) = clamp(
    1 - counterAcceptanceSlope * (counterAmount / initialOffer - 1),
    counterAcceptanceMin, counterAcceptanceMax
)
```

Defaults: `maxCounterRatio=1.35`, `counterAcceptanceSlope=2`, acceptance range `[0.10,1.00]`. Counteroffers on zero initial offer are invalid and prevented by precondition. Rerunning a packet with identical `requestId` must **not** roll another acceptance or reduce patience twice. On acceptance, settle via `EconomyService` as a single transaction; on rejection leave or continue per patience.

**Must-test cases:** over-budget request, amount with decimals, huge number, NaN/inf, missing offer ID, stale listing, repeated accept, repeated counter, discount negative, client claims fake buyer and cross-player UIDs.

## 8. Upgrade cost and roll speed

For level-based upgrades, price to buy **the next level** from level `n` is `ceil(baseCost × costMultiplier^n)`. Never purchase past `maxLevel`; cap and display next price consistently. AutoRoll has level `0/1` and one unlock price; opt-in toggle stops on insufficient coins, a full inventory or inactive profile.

- **Luck:** `luckFactor = 1 + 0.10 × level` used only in the weight formula.
- **RollSpeed:** `cooldown = max(minCooldown, baseCooldown − reductionPerLevel × level)`.
- **PlacementSlots:** `capacity = min(maxPlacementSlots, initialSlots + slotsPerLevel × level)`.
- **Apartment tier:** tier 1/2/3 cost and floor size from config; single apartment per player. Larger floor area may lower occupancy unless furniture count keeps up — a real balance tradeoff.

Prices/timing in the seed are tuning references and not secretly adjusted in UI code.

## 9. Acceptance tests and simulation

- RNG: 1,000,000 deterministic rolls per selected level (e.g. 0/5/15), expose observed vs expected tier distribution with tolerance derived from binomial sampling; confirm guaranteed pity separately. **Observed distribution with pity differs from raw weighted rates** — report both with and without pity.
- Pricing: golden cases with all same style, none, fraction, empty/blocked listing, occupancy segment boundaries, budget cap and 3x.
- 60-minute agent simulation: fixed and varying seeds; report distribution of total rolls, unique UIDs, styles owned/placed, coins held, coins spent, coins earned, time to each upgrade, apartment tier, Magnate visit timestamps, accepted offers and failure cases.
- Run at least 100 simulated independent sessions in addition to one trace session; report p10, median and p90 for time to first sale and relevant upgrades. Clearly state player policy (when rolling, placing, listing, accepting), since observed curves depend on it.
- Set concrete target thresholds only **after** first simulation evidence; do not fabricate product-market success targets.


---


<!-- SOURCE: docs/03-NETWORK-AND-SECURITY.md -->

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


---


<!-- SOURCE: docs/04-PROCEDURAL-ART-AND-SHOWROOM.md -->

# 04 — 3D Visual Direction, Procedural Builders & Showroom QA

## 1. Art direction: premium collectible toy

**Target look:** modern Roblox tycoon, stylized low-poly, deliberate proportions, thick material readability, polished silhouettes, controlled light. Geometry should communicate a **product category and stylistic language** from three camera distances. The result should resemble a cohesive line of collectible miniature furniture, **not unmodified cubes with color changes**.

**Material system:** `Enum.Material.SmoothPlastic`, `Wood`, `WoodPlanks`, `Fabric`, `Neon` and occasional `Glass` or `Metal` where appropriate. Colors are read from `GameConfig.visual.colorsByStyle`. All six styles contain four baseline swatches there: body, secondary, highlight and contrast. Use color variation as secondary to **geometry**; 30 recolored versions of five shared objects fail the visual gate.

**Typography:** showroom tags use readable unbranded UI typography, one line item name + secondary line rarity/style/category. Avoid clutter, image decals requiring unverified external asset IDs, copyrighted brands and neon oversaturation. Respect contrast for mobile viewing.

## 2. Scale and geometry conventions

The source measurements are meters, converted into Roblox studs with a single `studsPerMeter` (default 3). Common reference dimensions:

| Category | Nominal size in meters (W × D × H) | Default studs after scaling |
|---|---|---|
| Sofa | 2.20 × 0.90 × 0.85 | 6.60 × 2.70 × 2.55 |
| Bed | 2.00 × 1.60 × 0.75 | 6.00 × 4.80 × 2.25 |
| Table | 1.40 × 0.80 × 0.75 | 4.20 × 2.40 × 2.25 |
| Lamp | 0.45 × 0.45 × 1.65 | 1.35 × 1.35 × 4.95 |
| Decor | 0.65 × 0.65 × 0.85 | 1.95 × 1.95 × 2.55 |

Styles may modify subpart composition and localized proportions but must not violate the configured footprint/placement reservation without an explicit recorded exception. Store grid occupancy as integer cell sizes rounded up from nominal dimensions plus safety margin.

**World axes:** +Y up, +Z front by convention. `model:GetPivot()` must be at **bottom-center of contact footprint**, not the mesh center. Add a tiny, invisible anchored `Root` BasePart as the `PrimaryPart`; its pivot sits at bottom-center. Count it toward part budget. Parent all geometry into the `Model`; call `Model:PivotTo(targetCFrame)` for final placement. Root must be noncollidable, nonqueryable, non-touchable and invisible. Use `Model:GetBoundingBox()` for independent physical QA; do not mistake PrimaryPart placement for correct visual bounding geometry. Avoid physics jitter by anchoring decorative parts.

## 3. Visual construction library

Implement a small set of reusable primitives (not a pile of near-duplicate independent factory code):

- `makeRoundedBlock`: bevel illusion using inset faces + slim cylinder edges or wedges; avoid huge part count for every corner.
- `makeCylinderLeg`, `makeTaperedLeg`, `makePanel`, `makeSoftCushion`: surface and silhouette accents.
- `makeFabricSeat`, `makePillow`, `makeHeadboard`, `makeDomeShade`: category-specific controlled pieces.
- `makeNeonAccent`: explicit maximum, non-collidable, limited brightness.
- `makeBaseRoot`: ensures consistent pivot, `PrimaryPart`, model attributes and part counts.
- `makeLabel`: showroom-only `BillboardGui`/`SurfaceGui`, not included in production model part counts.

Avoid runtime `UnionAsync` for common builders: its cost and geometry unpredictability are not justified by a low-poly target unless explicitly profiled and shown superior. Unions can be used when advantageous, after measurement. `MeshPart` dependencies and imported external assets are not part of the procedural-only requirement.

## 4. Thirty furniture designs — uniquely identifiable

The IDs here correspond 1:1 to `data/furniture-catalog.seed.json`; naming is immutable after F1 approval.

| Style | Sofa | Bed | Table | Lamp | Decor |
|---|---|---|---|---|---|
| **Modern** | `modern_sofa`: modular low back, split cushions, metal feet | `modern_bed`: floating platform, thin headboard, layered pillows | `modern_table`: transparent inset, angled metal base | `modern_lamp`: long arch with offset dome | `modern_decor`: asymmetric ring sculpture |
| **Gamer** | `gamer_sofa`: pixel-like segmented armrests, distinct seams | `gamer_bed`: RGB headboard, framed pod silhouette | `gamer_table`: console desk with cable channel and support riser | `gamer_lamp`: hexagonal pulse light column | `gamer_decor`: multi-level holo totem, floating element |
| **Rustic** | `rustic_sofa`: exposed timber frame, deep soft cushions | `rustic_bed`: plank headboard, quilt strip | `rustic_table`: solid top with diagonal cross braces | `rustic_lamp`: wood lantern with cage and diffuser | `rustic_decor`: sculpted timber totem |
| **Minimalist** | `minimalist_sofa`: organic continuous cushion silhouette | `minimalist_bed`: extra-low Zen platform, one strong edge line | `minimalist_table`: very thin top, tapered rounded legs | `minimalist_lamp`: cantilever lamp with halo ring | `minimalist_decor`: stacked balanced stones |
| **Luxury** | `luxury_sofa`: rounded Chesterfield form with tuft details | `luxury_bed`: tall imperial tufted headboard | `luxury_table`: pale stone top, metallic base | `luxury_lamp`: faceted crystal lampshade | `luxury_decor`: gilded ring crown and floating centerpiece |
| **Cozy** | `cozy_sofa`: plump cloud cushions, oversoft arms | `cozy_bed`: thick bedding and pillow pile | `cozy_table`: organic hearth-like rounded tabletop | `cozy_lamp`: fabric cylindrical shade with gentle warm hue | `cozy_decor`: stacked books + folded blanket |

### Style signature rules

- **Modern:** horizontal silhouettes, cool material contrast, narrow structural accents; avoid excessive ornament.
- **Gamer:** crisp angles and lines, limited electric Neon highlights; no overbearing RGB on every item.
- **Rustic:** visible wood grain material, thicker joins and small constructive details.
- **Minimalist:** smooth continuous surfaces and negative space; lower part count preferred but silhouettes must remain intentional.
- **Luxury:** richer trim/tuft geometry, contrasting premium materials, restrained gold, selective effects.
- **Cozy:** rounded soft volume, fabrics, warm palette, layered cushions/blankets.

## 5. Rarity expression (adds identity, not visual noise)

| Tier | Visual treatment | Hard limit |
|---|---|---|
| Common | polished silhouette and one material highlight | ≤40 BaseParts total |
| Uncommon | extra seams/trim details | ≤45 BaseParts |
| Rare | material contrast and characteristic subassembly | ≤55 BaseParts |
| Epic | up to 2 subtle Neon-accent parts | ≤65 BaseParts |
| Legendary | selective particles, PointLight and restrained idle on one subassembly | ≤80 BaseParts |

Legendary VFX caps: `particlesPerSecond ≤ 5`, `light range ≤ 8 studs`, `brightness ≤ 0.6`, `idle amplitude ≤ 0.15 studs` and `idle ≤ 0.3 Hz` (all from `GameConfig`). If animated, animate *one isolated decorative part* rather than full model world transform to avoid moving occupancy/collision unexpectedly. Avoid per-instance `RunService.Heartbeat` loops: batch/update at a low centralized frequency or use TweenService with cleanup. Disable particles and idle in thumbnail/test contexts as appropriate. Do not claim low cost without a Studio performance reading.

## 6. Required builder contract

```luau
--!strict
export type BuildOptions = {
    preview: boolean?,
    effectsEnabled: boolean?,
}

-- Each dedicated builder returns an anchored, validated Model.
export type FurnitureBuilder = (options: BuildOptions) -> Model
```

Every builder MUST satisfy:

1. Creates one model, with exact stable `catalogId` attribute and exactly one valid root `PrimaryPart`.
2. Places pivot at the floor-contact center, with correct forward orientation and no geometry unintentionally below the floor.
3. Only uses supported materials and config-driven colors/numerical styling.
4. Fits configured category dimensions within an explicitly documented tolerance; visually cohesive but not identical to other same-category builders.
5. Meets rarity part budget (count descendant `BasePart`s, including invisible root and unions).
6. Creates no active scripting behavior that survives model destruction; clean up event connections/tweens/emitters.
7. Works in both server world and local `ViewportFrame` preview without requiring client authority.
8. Can build 100 instances in a deterministic automated stress test without errors or leaked references.

## 7. Showroom specification — hard F2 gate

Build a Studio-only visualization **separate from the live gameplay apartment**. Recommended organization: **six rows (styles) × five columns (categories)** with equal offsets and a clean neutral floor. Every item has readable name, rarity, and style/category tag. The rarest items may show VFX but effects must not obscure geometry.

Showroom generation is idempotent: re-run destroys/replaces the existing `Showroom` model, never stacks duplicates. Only runs if `RunService:IsStudio()` **AND** `GameConfig.debug.showroomEnabled` is true. It does not grant furniture, spend coins or alter DataStores. It must not be live in published public places. No external mesh/asset IDs required.

**Visual review deliverables:**
- One top/diagonal screenshot that shows **all 30 items and labels**.
- Six closer screenshots, one per style, each showing five items together.
- Optional 30 zoomed snapshots if owner requests quality changes; screenshots must reflect *real Studio output*, not AI-generated concept art.
- One builder QA summary listing 30 IDs, part counts, dimensions, pivot validation, parent hierarchy and warnings.
- Runtime note: Studio version, device/graphics quality if known, whether VFX and labels were actually tested.

**Automatic F2 fail:** missing a builder; 30 palette swaps; generic raw-box furniture; missing PrimaryPart/pivot; one item over part budget; effects leaking; showroom only partially generated; fake screenshot or no visual evidence while claiming visual approval.

## 8. Performance QA

Measure total BaseParts per item, 30-model showroom count, peak part count in a crowded apartment and graphical frame time on supported devices in Studio. Instrument construction time for building all items. Define perf targets only with observed baseline and appropriate test hardware; the listed part budgets are **hard model constraints**, not proof of stable FPS.


---


<!-- SOURCE: docs/05-PERSISTENCE.md -->

# 05 — Persistence, Profile Lifecycle & Schema Evolution

## 1. Chosen strategy

Use **ProfileStore** from the MadStudioRoblox project as the preferred session-locked data adapter, pinned to a verified release/commit when implementation starts. This supersedes the older ProfileService suggestion in the original brief. A different implementation is acceptable only if it demonstrably provides session locking, safe reconnects, retry/backoff, schema reconciliation and single-owner writes. **Do not build a custom homegrown locking algorithm if a maintained compatible library solves the need.**

ProfileStore's current API includes `ProfileStore.New`, `:StartSessionAsync`, `profile:Reconcile`, `profile.OnSessionEnd`, `profile:IsActive`, and `profile:EndSession`; verify the actual imported version before using it. `ProfileStore.Mock` supports isolated test profiles. ProfileStore already auto-saves; **do not add a second periodic `profile:Save()` job per player**. End the session on player leave and on shutdown. For ordinary rolls/places no save-on-action.

## 2. Durable profile shape (schema v1)

```json
{
  "schemaVersion": 1,
  "coins": 250,
  "inventory": [
    {"uid":"uid_001","catalogId":"modern_sofa"}
  ],
  "placed": [
    {"uid":"uid_002","catalogId":"rustic_table","cellX":8,"cellZ":6,"quarterTurns":1}
  ],
  "pityNonEpicStreak": 0,
  "upgrades": {"luck":0,"rollSpeed":0,"autoRoll":0,"placementSlots":0},
  "apartmentTier": 1,
  "magnate": {"remainingActiveSeconds":1800,"pendingVisit":false},
  "revision": 1
}
```

**Example only:** `uid_001` is illustrative; actual UID is server-generated. The saved `remainingActiveSeconds` is initialized from a server-random exponential draw, **not fixed to 1800**; shown value is sample data. No Roblox `Instance`, `Vector3`, `CFrame`, userdata, nonfinite number, cycles or functions can be persisted. Never store visual Parts or UI state in DataStore.

**In-memory-only state:** active offer ID, quote/budget, listing in-flight lock, client connection handles, command dedup cache, auto-roll temporary timers, UI animation progress, current world Models. Session expiry and fresh offer generation are recalculated when resuming. `AutoRoll` level is saved, but *currently running toggle* defaults OFF after reconnect to avoid surprise coin spending.

## 3. Invariants and validators

- `coins`: integer in `[0, GameConfig.currency.maxCoins]`.
- `pityNonEpicStreak`: integer in `[0, pityThreshold−1]`.
- `inventory/placed`: bounded arrays, no shared or duplicate `uid`; every `catalogId` exists.
- `placed`: valid integer cell coords, legal quarter turns, no geometry overlap under current tier/config and no capacity overflow.
- `upgrades`: levels in configured valid ranges; autoRoll ∈ `{0,1}`.
- `apartmentTier`: one of configured tiers. Never read a client-specified tier as authoritative.
- `magnate.remainingActiveSeconds`: finite nonnegative; at most one pending visit flag.
- `revision`: finite, monotonic integer.

On repairable old-data issues, migrate or sanitize with explicit logged reason and tests. On ambiguous ownership/conflicting inventory and placed state, **do not silently delete player furniture**. Quarantine/deny mutation, log and offer developer recovery path. On session/data-store outage, do not give the player a blank save that later overwrites real progress.

## 4. Session lifecycle pseudocode

```text
PlayerAdded:
  assign lifecycle LOADING
  profile = Store:StartSessionAsync(key, Cancel=player has left)
  if profile == nil: deny gameplay / kick with recoverable message
  profile:AddUserId(player.UserId) where compatible
  profile:Reconcile()
  migrate schema vN -> vN+1 (if required, tested and reversible)
  validate references and all persisted ranges
  attach OnSessionEnd => stop all economy commands; clean up; notify/reject
  if player has left while loading: EndSession and abort
  construct/reconcile apartment from plain data
  mark READY; publish sanitized initial snapshot

PlayerRemoving / BindToClose:
  atomically stop timers/auto-roll and in-flight command admission
  if profile exists: EndSession()
  remove references and world instances
```

Do not assume session lock release succeeded on a crash; the library handles collision semantics. Never force `Steal=true` during normal player load. A session can be lost unexpectedly: check `IsActive()` immediately before each no-yield economic mutation and abort after loss.

## 5. Studio and production separation

By default, **Studio uses ProfileStore.Mock**, which persists only within mock execution and must never touch production keys. For dedicated DataStore integration QA, switch explicitly to a separate **test published experience** and `developerTestStoreName`, with documented setup and safeguards; never enable Studio API access for the live production game just to ease testing. Roblox notes that Studio API service testing can access the same live data if configured unsafely.

## 6. Writes and session locking

- Ordinary state mutations update the active in-memory profile only; ProfileStore's auto-save persists periodically.
- `PlayerRemoving` / server close calls `EndSession()`; library performs final save and release where possible.
- Retry/backoff must follow the imported library's actual behavior; config numbers are for supplementary adapter operations **only** if these are truly needed, never a duplicate ProfileStore retry scheduler.
- Saved objects are versioned as a whole. Sale changes debit/credit/inventory together before the next persistence cycle; avoid storing partial sale ledger in separate keys.
- `profile:Save()` is reserved for future **explicitly approved critical durability use cases**; not called on every roll, sale or placement as part of MVP.

## 7. Migration and corruption recovery

Version field increments only when save structure changes. Write `migrateV1toV2` as a pure function with input/output tests and preserve a backup in development. Distinguish newly missing fields from corrupted conflicting data. Expose an internal diagnostic report (never client-facing raw profile) explaining schema, rejected record and recovery action.

## 8. Integration QA

1. Save and rejoin: coins, pity, upgrades, inventory and placed coordinates intact.
2. Join two server instances rapidly: one active owner, no stale overwrite; attempt simultaneous load.
3. Kill/crash server after sale but before the next auto-save: only **whole previous or whole new profile state**, never currency credited with furniture remaining consumed or vice versa.
4. Simulate ProfileStore failure to load: no player economic access, no blank replacement profile.
5. Simulate session end during a command: no post-lock currency update.
6. Test profile from Studio mock: verify no production key changed.
7. Test that the Magnate remaining-time/pending flag survives reconnect without reset or duplication.

**Release blocker:** Any reproducible item duplication, double-credit, silent profile recreation or invalid session ownership.


---


<!-- SOURCE: docs/06-USER-EXPERIENCE.md -->

# 06 — UI/UX and Player Feedback Contract

## 1. Interface philosophy

The game should feel like a modern, friendly premium Roblox experience, not a database admin panel. Prioritize **one obvious primary action** and responsive animation while preserving clarity: roll, inspect, place, sell. UI is a visual controller over server data, **never an economic authority**.

## 2. Player journeys

**First session:** player sees empty apartment, coin total, roll button, inventory tray. First roll reveals item + rarity + style, invites placement. After at least one placement, `List Apartment` becomes actionable. Offer panel explains style match and occupancy. Sale animation is short and cannot display success before the server acknowledgement.

**Returning player:** load authoritative profile; restore placed furniture after profile validation. Active listing/offers from prior runtime are not restored by default: user begins in editable apartment, with furniture still intact. Auto-roll defaults OFF even if unlocked.

## 3. Desktop screen model

```text
┌─────────────────────────────────────────────────────────────────────┐
│  COINS 2,480  |  Luck Lv.2  |  Roll cooldown  |  UPGRADES           │
├──────────────────┬─────────────────────────────────┬────────────────┤
│ INVENTORY        │  APARTMENT / 3D VIEWPORT        │ BUYER / SALE   │
│ cards, rarity    │  preview grid, placement ghost   │ current offer  │
│ style, filter    │  rotate, blocked cells feedback  │ affinity      │
│                  │                                 │ budget/timer   │
├──────────────────┴─────────────────────────────────┴────────────────┤
│ [ROLL (60)]         [AUTO-ROLL OFF]        [LIST APARTMENT]           │
└─────────────────────────────────────────────────────────────────────┘
```

Mobile adapts to **stacked collapsible trays**: apartment viewport remains largest, inventory becomes bottom sheet, buyer offer becomes a modal or bottom sheet, interaction buttons don't obscure furniture. Avoid intricate drag precision as the only input method; support tap-to-select / tap-to-place and touch rotation button.

## 4. Required screens/panels

| Component | State | Required feedback |
|---|---|---|
| Roll button | ready, cooldown, insufficient funds, inventory full, loading | server price and cooldown; authoritative errors |
| Reveal | pending, returned rarity/item, exceptional tier | rarity color, name, sound/VFX; no fake pre-drawn reward |
| Inventory | 0..cap items, selected item UID | style/category/rarity, placement affordance |
| Placement | valid ghost, blocked ghost, rotation, cancel | green/readable valid cue vs red/readable error, grid snap |
| Apartment info | tier, available slots, occupied ratio | number placed and capacity, listing readiness |
| Buyer offer | style identity, amount, timer, current state | style affinity %, occupancy factor, buyer phrase |
| Negotiation | counter amount bounded, patience, countdown | acceptance/rejection/exit, no infinite retries |
| Upgrades | current level/cost/cap, auto unlock | server-confirmed purchase, no negative balance |
| Save/loading | loading, retry, unavailable | safe blocking state, not a false "saving complete" badge |

## 5. Visual interaction timing

Use mild easing and short animations; maintain input responsiveness. Roll reveal can use rarity anticipation effects, but the actual result is returned by the server and cannot be selected by client animation state. Epic uses restrained Neon; Legendary can briefly amplify particle/light effect within performance budget. Animations should be cancellable/skip-safe for low-power devices and should never call the roll endpoint a second time on animation completion.

## 6. Camera and placement controls

Desktop: click to select ghost target, `R` rotates by 90°, click to commit, `Esc` cancels. Mobile: tap to preview/commit, one clear rotate button, cancel button. Camera uses bounded orbit/pan/zoom without entering walls or exposing other players' areas. Mouse/touch raycasts only choose tentative grid coordinates; server validates final integer cellX/cellZ and quarterTurns. On server rejection, return same UID to selection state and display the error; do not duplicate visual copies.

## 7. Quality and accessibility

- Never rely on red/green alone: icons, words and outline styles distinguish valid and invalid.
- Strong contrast in title/subtitle and critical currency buttons; rounded surfaces don't reduce legibility.
- Render a rarity name in text in addition to color.
- Respect locale (initial UI text may be English; localization-ready keys recommended, not full localization system in MVP).
- Avoid proximity-only controls, tiny touch targets and hover-only explanations.
- Buyer dialogue is fixed authored text from customer profiles, not an unmoderated chat surface.

## 8. Review proof

Capture actual Studio screenshots of desktop and emulated mobile views. Show ready/blocked roll, selected placement, full slots, one normal offer, Magnate offer and successful sale confirmation. Record whether the screenshot is a mocked UI shell or connected to functioning server logic.


---


<!-- SOURCE: docs/07-PHASE-GATES.md -->

# 07 — Phased Delivery Plan and Definition of Done

## 1. Governing rules

The MVP is delivered in **exactly six phases**. A phase is complete only if its tests and evidence criteria pass; code written ≠ feature verified. The agent **must stop** after every phase, hand over the result, and await explicit authorization to continue. F2 additionally needs owner **visual approval** of all 30 showroom models before F3. New features are prohibited without a scope change and written approval.

At the start of every phase, print **exactly five numbered lines**: scope/files; interfaces; implementation/validation; checks/evidence; risks/acceptance. Use `templates/PHASE_REPORT.md` at the end.

**Status enum:** PASS (evidence present), FAIL (reproducible defect), NOT RUN (verification never executed), BLOCKED (external dependency). Do not convert NOT RUN into PASS with assumptions.

## F1 — Foundation, Rojo, Config, Catalogs

**Deliver:**

- Valid Rojo project layout; `src/shared`, `src/server`, `src/client` where declared; startup module wiring without gameplay.
- `GameConfig.luau` typed and validated; catalog IDs and base values resolved from GameConfig; `CustomerProfiles.luau` with numeric budgets/patience resolved from GameConfig.
- `Types.luau` for furniture, customer, player profile, grid, rarity and server/client protocol contracts; strict code conventions.
- Source-level validation tooling and deterministic data checks; exactly 30 builders **registered by ID** later (do not build their real art here).
- Updated README with actual install/build/run steps **executed or clearly marked NOT RUN**.

**PASS gate:** valid Rojo mapping; exactly 30 unique catalog IDs and 30 unique style/category pairs; six unique customer styles/IDs; all five rarities represented; baseline probabilities sum to 100; config-only tuning; no Luau type/lint errors where the toolchain is available. No unauthorized later-phase gameplay. **Stop.**

## F2 — Procedural Furniture Factory and Visual Showroom

**Deliver:** 30 separately distinguishable geometry builders; shared primitives; palette/material rules; rarity visual treatments; correct pivots and bounds; showroom generator six rows × five columns; Studio-only safeguard; automatic model inspection.

**PASS gate:** 30/30 models built with labels, correct ID/PrimaryPart/base pivot, category footprint, <=40/45/55/65/80 parts by rarity; no errors/leaks; screenshots of all 30 in one view plus six style-row captures from **real Studio**. The user must explicitly approve the actual look. **STOP unconditionally before F3.**

**No fake workaround:** generated reference art or AI concept renders are not proof of runtime builder output. A builder registry containing 30 names with five duplicated geometries fails.

## F3 — Server RNG, Inventory, Reveal UI

**Deliver:** `RollService`, single-command debit/issue, unique UID, pity, cooldown, inventory cap, auto grant safety, inventory UI and rarity animation. May use **ephemeral test data** at this stage. Auto-roll upgrade not required until F6.

**PASS gate:** base weights, luck reweighting, pity at 50, seeded tests; no-client RNG authority; rollback on failed debit; UID collision resistance; rate limits; inventory display uses server data; 1 and 2 Studio player run and clear error display. Fake rarity packets or repeated requests cannot issue free items. **Stop.**

## F4 — Grid Placement and Apartment Shell

**Deliver:** authoritative apartment grid with walls/blocked entrance, player ownership, local preview, rotate 90°, removal/storage, stale revision errors and room camera; `ApartmentService` safe state transitions; one apartment per user.

**PASS gate:** every part of furniture stays within allowed floor footprint after rotation; no overlap; UID moves inventory ↔ placement exactly once; server rejects collision and cross-player placement; floor tier geometry consistent with configuration; desktop and mobile placement tested. 90°×4 returns original orientation. **Stop.**

## F5 — Customers, Quotes and Negotiation

**Deliver:** five ordinary buyer profiles + one timed Magnate, listing state, affinity and occupancy price, budgets, countdowns, negotiation, atomic sale consumption and receipt; offer/buyer UI.

**PASS gate:** golden formula tests for affinity/occupancy/budget/Magnate; buyer time stochastic and independent of listing click count; no duplicate settlement; decline/expiry/patience behavior; empty apartment cannot list; sale removes placed UIDs once and credits coins once. Fake client prices refused; latency/disconnect tests run where feasible. **Stop.**

## F6 — Upgrades, Real Persistence, Economic Simulation

**Deliver:** Luck, RollSpeed, AutoRoll, PlacementSlots and apartment tier upgrade purchases; ProfileStore schema v1 with session locking and safe lifecycle; persisted pity, inventory, placed set, upgrades, coins and Magnate countdown; one-hour seeded economy simulator and report.

**PASS gate:** all upgrades caps and prices; auto-roll honors funds/limits; data load/save and 2-server session lock QA, no partial transactions; test in Studio with Mock and separate test experience for real DataStore integration; 60-minute trace plus multiple random seeds, coin curve, acquisition times, observed rarity frequencies and Magnate intervals; test report with caveats. Only after F6 can a deployment candidate be discussed. **Stop.**

## 2. Cross-phase acceptance matrix

| Requirement | F1 | F2 | F3 | F4 | F5 | F6 |
|---|:---:|:---:|:---:|:---:|:---:|:---:|
| Config/catalog/customer source | **X** | verify | verify | verify | verify | verify |
| 30 unique procedural builder outputs |  | **X** | verify | verify | verify | verify |
| RNG, luck, pity | contract |  | **X** |  | verify | simulate |
| Inventory + unique UIDs | contract |  | **X** | **X** | verify | persist |
| Placement, rotation, grid | contract | visual |  | **X** | verify | persist |
| Style-driven pricing and negotiation | contract |  |  |  | **X** | simulate |
| Magnate time model | contract |  |  |  | **X** | persist |
| Upgrades | config |  |  | tier template |  | **X** |
| ProfileStore session locking | schema |  | mock | mock | mock | **X** |
| Studio/user visual QA | setup | **X** | **X** | **X** | **X** | **X** |
| 60-minute balance simulation | schema |  | RNG tests |  | math tests | **X** |

## 3. Handoff contract

At each gate, the engineer submits a self-contained report that allows another person to reproduce results without interpreting hidden reasoning. Include: changed file list, exact commands, error log excerpts, environment, screenshots when available, PASS/FAIL/NOT RUN for each criterion, major tradeoffs and a known-issues list classified P0/P1/P2.

- **P0:** exploit, duplication, data corruption, no ability to join or complete core loop. Block next gate.
- **P1:** material gameplay or visual failure affecting many users; block sign-off for affected phase.
- **P2:** limited cosmetic/usability issues with safe workaround; may document but require owner decision.

If tests cannot be performed due to unavailable Studio, report NOT RUN and request manual visual/runtime verification **without claiming completion**. No surprise F7 and no feature creep.


---


<!-- SOURCE: docs/08-QA-AND-EVIDENCE.md -->

# 08 — Quality Assurance, Test Matrix and Evidence Standard

## 1. Evidence model

This follows the disciplined inspector-style principle: **a claim has a provenance and a limit**. A static analysis can prove source-level facts; it cannot prove what happens inside a Roblox runtime. A simulation can prove behavior under modeled assumptions; it cannot establish real player retention. A single showroom screenshot cannot prove all 30 builders have correct collision bounds.

**Evidence classes:**

| Level | Kind | Examples | Does NOT prove |
|---|---|---|---|
| E0 | Planned | TODO, ADR, unimplemented spec | working code |
| E1 | Source inspected | file path, code section, type annotation | successful build |
| E2 | Tool checks | Rojo build, formatter, lint/typecheck | game works online |
| E3 | Automated behavior | seeded unit/property tests, mock profiles | Studio rendering or live DataStore |
| E4 | Studio runtime | recorded Studio Play, two-player test, actual hierarchy | full production conditions |
| E5 | Owner acceptance | approved showroom and UX captures | future performance/retention |

No automatic upgrading of a claim from lower to higher class. Record command, machine or tool, time, inputs/seed, actual output and known limitations. See `templates/EVIDENCE_LEDGER.md`.

## 2. Test strategy per layer

**Pure math tests:** `RarityMath`, `OfferMath`, `OccupancyGrid`, `NegotiationMath`, upgrade price and profile migrations; run with injected RNG/clock and no Studio dependency where the chosen test harness supports it.

**Service tests:** fake profile adapter with recorded mutations; fake network gateway; inspect errors, rollback and UID ownership on every command. Enforce no yield during transactional mutation.

**Studio integration:** Rojo sync/build, client/server run, actual physical models, camera, UI, animations, player join/leave, 1-player and multi-player mode; mobile emulation for touch.

**Persistence QA:** ProfileStore Mock; then separate test published experience with API access; test lost session, simultaneous joins, reconnect, stop/start, explicit failure injection. Never use production keys.

## 3. Detailed test catalog

| ID | Domain | Input / action | Expected result |
|---|---|---|---|
| RNG-01 | rarity | level 0 large sample, pity off | sample approximates 60/25/10/4/1 within statistical confidence |
| RNG-02 | luck | levels 0, 5, 15 | monotone increase in relative upper-tier probabilities; total exactly 1 |
| RNG-03 | pity | 49 non-Epic+, next roll | 50th yields Epic or Legendary, resets streak |
| RNG-04 | pity | Epic at roll 2 | streak reset and next 49 safety window begins |
| RNG-05 | abuse | 10 duplicate roll requests | no extra debit/items, rate limit + cooldown |
| INV-01 | unique UID | same catalog item twice | distinct UID, one owner each |
| INV-02 | sale | sell apartment, inspect unplaced | only placed UIDs consumed; unplaced preserved |
| PLC-01 | bounds | place rotated sofa on room border | reject overflow; no ghost furniture left |
| PLC-02 | collision | two placements overlapping | second rejected, inventory unchanged |
| PLC-03 | concurrency | REMOVE and LIST same revision | exactly one wins and revision advances |
| PLC-04 | ownership | player A uses B's UID | reject `NOT_OWNER` |
| PLC-05 | rotation | four quarter-turns | returns initial footprint/orientation |
| OFR-01 | formula | 1000 base, affinity .75, factor 1, RNG 1 | base offer 1200 before cap |
| OFR-02 | budget | final pre-cap greater than budget | final offer exactly budget |
| OFR-03 | Magnate | ordinary-like quote 1200, budget 7000 | rare quote 3600 |
| OFR-04 | empty | list with zero placed UIDs | reject, no customer scheduled |
| OFR-05 | occupancy | x=0, .12, .35, .65 | specified piecewise values/boundaries |
| OFR-06 | stale offer | accept after expiry | no credit, stale/expired response |
| NEG-01 | counter | amount > budget or >1.35x | reject without patience loss |
| NEG-02 | patience | last failed counter | buyer leaves, no settlement |
| NEG-03 | replay | same requestId for counter | no second RNG draw or patience consumption |
| SAL-01 | idempotency | send ACCEPT twice | one credit and one consumption only |
| SAL-02 | race | two ACCEPT requests simultaneously | one successful settlement |
| SAL-03 | integrity | session ends mid-offer | no post-lock settlement |
| UP-01 | price | max level and overflow | no purchase past cap, no negative coins |
| UP-02 | auto-roll | full inventory or empty funds | stops automatically without overdraft |
| DAT-01 | reconnect | save inventory, pity, tier | all state restored after real test round trip |
| DAT-02 | lock | same user in two servers | exclusive session ownership; no stale overwrite |
| DAT-03 | outage | profile unavailable | no blank data replacement, commands blocked |
| VIS-01 | builders | all 30 builder IDs | correct model name, `PrimaryPart`, floor pivot |
| VIS-02 | part budget | each rarity | <= configured BaseParts threshold |
| VIS-03 | showroom | run generator twice | 30 models, not 60; 6x5 labels, clean teardown |
| VIS-04 | mobile | test actual UI | roll/place/rotate/list/offer usable without mouse |

## 4. Fuzz / property-based cases

Probe malicious/edge input: `nil`, number instead of string, empty and 10KB strings, huge negative/positive integers, nonfinite floats, fractional grid cells, unknown keys, nested cyclic tables (where transport permits), destroyed Instances, missing offer IDs, random UIDs, rank outside enum and cross-player identifiers. Responses must be explicit failures; never crash the whole service or mutate wallet/items.

**Global invariants to assert:**

```text
sum of normalized rarity weights == 1 within epsilon
0 <= pityStreak < pityThreshold
coins is integer and >= 0
unique UID over inventory + placed
placedCount <= permitted slot capacity
all placed footprints inside valid unblocked floor grid and disjoint
no sale can settle twice for same active listing revision
all buyer quotes <= buyer budget and >= 0
completed sale: old placedUIDs removed + exact negotiated coins added together
```

## 5. Performance and visual checks

Instrument total Parts/Model and number of particle/PointLight instances by rarity. Measure showroom generation time and approximate memory/graphics performance on Studio test hardware. Use Roblox MicroProfiler/diagnostic tools when available; preserve device specs and sample methodology. Do not set an unsupported FPS claim in the report; publish real measurements. Capture the complete showroom and six style-row images before declaring visual acceptance.

## 6. Fault injection and release blockers

Simulate player leaving mid-load, disconnect mid-listing, repeated actions, DataStore outage, 2-server competition, rejected budget-cap counteroffer, game shutdown during auto-roll. **Any reproducible currency duplication, ownership bypass, partial sale, corruption, unsafely reused UID, or production profile overwrite is P0.**

No runtime test access? Deliver source/tests, mark E4 `NOT RUN`, and give exact manual Studio test steps. Never invent or imply evidence that does not exist.


---


<!-- SOURCE: docs/09-WORKFLOW-AND-RELEASE.md -->

# 09 — Developer Workflow, Code Review and Release Governance

## 1. Day-to-day workflow

`issue / authorized phase -> read contract -> five-line implementation plan -> implement small coherent changes -> static checks -> deterministic tests -> Studio QA -> evidence ledger -> review -> owner approval -> next phase`.

Do not combine multiple phases in one PR simply because generating code is fast. Prefer a separate branch per phase (`feat/f1-foundation`, `feat/f2-showroom`, etc.) and focused commits. Never claim a commit SHA unless GitHub/`git` actually returned one.

## 2. Local toolchain

Use an installed, pinned version of Roblox Studio, Rojo v7, a Luau-aware formatter such as StyLua, and a linter (Selene) plus Studio/Luau-LSP diagnostics as available. Prefer version lock through a tool manifest if tool management is available to the agent. **Do not invent unverified pinned versions**; capture `--version` outputs at implementation time.

Typical source commands (run only if installed and verify exact flags):

```bash
python tools/validate_spec.py
rojo build default.project.json -o build/FlipMyApartment.rbxlx
stylua --check src
selene src
```

The Rojo build above is a **syntax/sync artifact**, not runtime proof. Some lint/typecheck tools need `sourcemap.json` and Roblox definitions; configure those in F1 and record the exact command used.

## 3. Code review checklist

- Functionality matches current phase gate; forbidden features not present.
- Strict types; no circular module references; single tuning source; explicit constructors and disposal.
- Server authority and remote checks; no use of prices/client IDs supplied by client.
- `uid` uniqueness, stateRevision guard and non-yield economic transactions covered by tests.
- New VFX/Parts within budgets and measured visual QA.
- Persisted schema version and migration tests if changed.
- Tests/failure cases and `README` instructions updated.
- Evidence ledger recorded with real commands, not inferred outcomes.
- Backward-compatibility concerns and rollback approach documented.

Use `templates/PR_CHECKLIST.md`.

## 4. Definition of done vs deployment

**DoD F1–F5** means code and documented phase checks are implemented to that phase's extent, not that the game is safe to publish. Phase F6 introduces durable data and complete economic integration. **Public release remains blocked** until a formal quality gate checks owner-approved art, Studio behavior, security and persistence.

A successful test run cannot guarantee production reliability. Perform a separate Roblox staging/release candidate, version pinned source, confirm no Studio debug showroom or mock data mode in production, test with staged profiles and monitor early errors.

## 5. Rollback and data protection

- Preserve commit SHA for release builds and profile schema version.
- Prefer code-only rollback when persisted schema is unchanged.
- Any schema migration must be forward compatible or explicitly include recovery strategy; downgrading code into a newer schema without a guard is prohibited.
- A P0 in currency/persistence stops release immediately; never "fix" by resetting player profiles without owner consent and evidence.

## 6. Agent conduct and handoffs

Senior standards require changing assumptions when runtime evidence disproves them, not rewriting the evidence. Separate **observed**, **inferred**, **untested**, and **proposed** statements. If the Roblox API does not support an assumed method, update ADR/spec and implement a supported alternative while preserving intended behavior.

Every agent handoff includes exact file paths, behavior, commands, unresolved errors and the requested approval. A new agent can resume without hidden conversational context. The only reason to ask a question mid-phase is a hard business decision that changes scope or requires approval; no more than two objective questions.


---


<!-- SOURCE: docs/10-DECISIONS-AND-RISKS.md -->

# 10 — Architecture Decisions, Assumptions & Risk Register

## 1. Recorded decisions

| ID | Decision | Why | Implication |
|---|---|---|---|
| ADR-001 | Server authoritative, Rojo, typed Luau | prevents client economy forgery and supports repo review | more server validation/tests |
| ADR-002 | Count-based affinity, pity at 50, furniture consumed | keeps product mechanics faithful and blocks infinite resales | count-based cheap decor may skew offers; monitor |
| ADR-003 | ProfileStore on F6 | session ownership and autosave are nontrivial | avoid duplicate save scheduler |
| A-004 | One current apartment; `placementSlots` = placed items | resolves ambiguous phrase without multi-apartment creep | larger apartments unlock by tier |
| A-005 | Six buyer profiles, Magnate owns Luxury taste | exactly six buyers and six styles | ordinary Luxury demand is less frequent |
| A-006 | Dimensions in meters × global scale | real Roblox avatar proportions | map grid and 3D footprints consistently |
| A-007 | Buyer budget caps after Magnate ×3 | economically safe and honest | 3× not unconditional in all states |
| A-008 | Studio Mock prior to F6 persistence | phases remain independently testable | cannot publish prior to F6 |

## 2. Risk register

| Risk | Probability | Impact | Detection | Mitigation / owner decision |
|---|---|---|---|---|
| R01: inflation from rare items or Magnate | medium | high | simulation sale yield/time series | adjust costs/budget in GameConfig only, rerun 60-min test |
| R02: players cannot reach ideal occupancy early | high | medium | floor ratio distribution at starting slots | adjust idealFrom, floor tier, or slot economy after evidence |
| R03: style count can be gamed by low-value decor | medium | medium | golden tests: one expensive wrong-style + cheap matching | preserve requested formula for MVP; revisit only with approval |
| R04: Luxury has only rare specialist customer | high | medium | profit by style in simulation | document tension; consider future profile mix only outside frozen scope |
| R05: 30 procedural models look identical | medium | high | all-item showroom screenshots, owner visual gate | enforce unique silhouette matrix and visual QA |
| R06: part budget but mobile FPS unstable | medium | high | Studio device emulation/performance test | reduce lights/effects, shared primitive complexity |
| R07: session race/duplicate credit | medium | critical | concurrency and 2-server tests | authoritative revision + ProfileStore + single mutation |
| R08: autosave loss window perceived as corruption | medium | high | crash/rejoin reliability test | coherent whole-profile snapshots; document unavoidable recent unsaved progress window |
| R09: client/server UI divergence | medium | medium | high-latency commands/rollback test | versioned snapshots + pending UI states |
| R10: unavailable Studio execution in agent environment | high | medium | evidence matrix E4 NOT RUN | manual QA instructions; do not claim complete gate |
| R11: source and config keys drift | medium | high | validation script + F1 Luau typed tests | canonical config and ID references |

## 3. Open product decisions (not blockers for F1)

**No questions required to start.** The current baseline resolves sensible assumptions. Owner review may change only after observing concrete evidence:

- Whether the Magnate should use a different customer preference in future versions (frozen for MVP).
- Whether affinity should eventually become value-weighted instead of unit-weighted (frozen count-based for MVP).
- Whether the best occupancy interval should change after F6 simulation.
- Whether showroom art/brand palettes satisfy creative direction (explicit F2 owner approval).

## 4. Decision discipline

Every new ADR documents: context, available options, decision, positive/negative consequences, security impact, reversibility, test/evidence needed, and phase approval. Do not silently drift assumptions because implementation became inconvenient.


---


<!-- SOURCE: docs/11-DATA-DICTIONARY.md -->

# 11 — Data Dictionary, Catalog Contract & Validation

## 1. Sources of truth

- `data/game-config.seed.json`: **sole baseline for tunable numeric values** (prices, weight, rarity threshold, budgets, dimensions, timers, upgrades, limits, visual numeric tuning). Runtime F1 implementation is `src/shared/GameConfig.luau`; after F1 the game config module is the canonical running source, and seed should be kept in sync for documentation/validators.
- `data/furniture-catalog.seed.json`: ID, name, style, category, rarity, visual brief and builder ID. No independent `baseValue` number to duplicate; runtime `FurnitureCatalog` resolves `baseValue` by matching ID in GameConfig.
- `data/customer-profiles.seed.json`: ID, name, preferredStyle, `rare` and authored dialogue. No duplicated budget/patience numbers; runtime `CustomerProfiles` resolves them from GameConfig.
- `src/shared/Types.luau`: authoritative typed interfaces, discriminated unions and error codes at runtime.

Do not put invisible gameplay values into UI modules, Builders or tests. Test constants for known outcomes are allowed only as **test fixtures** and not copied into live gameplay.

## 2. Enumerations

| Type | Values | Condition |
|---|---|---|
| `Rarity` | Common, Uncommon, Rare, Epic, Legendary | 5, each populated |
| `Style` | Modern, Gamer, Rustic, Minimalist, Luxury, Cozy | exactly 6 |
| `Category` | Sofa, Bed, Table, Lamp, Decor | exactly 5 |
| `UpgradeId` | luck, rollSpeed, autoRoll, placementSlots | exactly 4 |
| `ApartmentState` | EDITING, LISTED, OFFER_ACTIVE, SOLD | finite state transitions |
| `OfferState` | PENDING, ACCEPTED, DECLINED, EXPIRED, BUYER_LEFT | server controlled |
| `CommandResult` | OK, PROFILE_NOT_READY, RATE_LIMIT, COOLDOWN, INVALID_PAYLOAD, INVALID_AMOUNT, INSUFFICIENT_FUNDS, INVENTORY_FULL, NOT_OWNER, INVALID_POSITION, OCCUPIED, STALE_STATE, DUPLICATE_REQUEST, LISTING_NOT_READY, OFFER_EXPIRED, CAP_REACHED, SERVER_ERROR | stable symbolic codes |

## 3. Furniture catalog row

```luau
export type FurnitureDefinition = {
    id: string, -- permanent canonical ID, e.g. "modern_sofa"
    name: string,
    style: Style,
    category: Category,
    rarity: Rarity,
    baseValue: number, -- computed from GameConfig.FurnitureBaseValues[id]
    builderId: string, -- maps to a dedicated procedural builder
    visualBrief: string, -- designer guidance, not an economic multiplier
}
```

**Invariant:** 6 × 5 = 30 exact rows, no duplicate pair, no missing price, no missing builder contract. IDs are immutable across releases; changing the display name is safe but changing an ID without a migration would invalidate persisted inventory.

## 4. Customer profile row

```luau
export type CustomerProfile = {
    id: string,
    name: string,
    preferredStyle: Style,
    rare: boolean,
    dialogue: string,
    budgetMin: number, -- GameConfig.customers.settingsById[id]
    budgetMax: number,
    patience: number,
}
```

**Invariant:** 6 unique customer IDs, 1 rare customer (The Magnate), one preferredStyle per profile, all six styles represented, budgets positive and ordered. Patience applies to attempts on one current offer, not persistent customer relationship state.

## 5. Player persistence schema

| Field | Type | Invariant | Origin |
|---|---|---|---|
| `schemaVersion` | positive integer | equal to accepted or migratable schema | DataService |
| `coins` | nonnegative integer | ≤ currency.maxCoins | EconomyService |
| `inventory` | array of `{uid, catalogId}` | global UID uniqueness; known catalog ID; ≤ cap | Roll/Apartment |
| `placed` | array of `{uid,catalogId,cellX,cellZ,quarterTurns}` | UID unique, legal coords/rotation/collision | ApartmentService |
| `pityNonEpicStreak` | integer | [0,49] | RollService |
| `upgrades.luck` | integer | ≤ config max | EconomyService |
| `upgrades.rollSpeed` | integer | ≤ config max | EconomyService |
| `upgrades.autoRoll` | integer | 0 or 1, unlock only | EconomyService |
| `upgrades.placementSlots` | integer | ≤ config max | EconomyService |
| `apartmentTier` | integer | valid configured tier | ApartmentService/EconomyService |
| `magnate.remainingActiveSeconds` | finite number | ≥ 0; no offline decay | CustomerService |
| `magnate.pendingVisit` | boolean | only one pending visit | CustomerService |
| `revision` | integer | monotone, increased on mutation | DataService |

No duplicated persisted `sumBaseValue` or `styleAffinity`: those are recomputed on server from the persisted catalog IDs and listing snapshot. A listed in-memory item includes immutable revision for offer stability.

## 6. World/client transient models

`ClientStateSnapshot` includes sanitized coins, catalog metadata of *owned items*, placed positions, cooldown end time, upgrade levels and *public* offer information. It excludes session lock identifiers, secure random draws, the profile object, private server clocks used to schedule draws, internal role/permission flags and other players' inventory.

`PlacementRequest`: `{itemUid: string, cellX: int, cellZ: int, quarterTurns: 0|1|2|3}`. Never accept `CFrame`/Parts or freeform Lua code.

`ListingSnapshot`: immutable `listingId`, `apartmentRevision`, `placedUids[]`, `sumBaseValue`, `createdServerTime`. `Offer`: `offerId`, `listingId`, `buyerId`, server-computed `amount`, `budget`, `expiresAt`, `patienceRemaining`; generated and retained on server.

## 7. Numeric config grouping

| JSON branch | Covers |
|---|---|
| `currency` | opening coin balance, roll cost, currency safe range |
| `rarity` | weights, tier rank, luck reweight exponent, pity threshold |
| `rolling` | cooldown, speed upgrade step, auto-roll bound |
| `furnitureBaseValues` | 30 numeric base value entries keyed by catalog ID |
| `placement` | studs-per-meter, grid, footprint, inventory/slot caps, tier sizes, part budget |
| `occupancy` | continuous piecewise occupancy penalty knots |
| `offers` | style multiplier, randomness, magnitude, timers and negotiation |
| `customers.settingsById` | budgets and patience of six profiles |
| `upgrades` | max levels and price curves |
| `remoteLimits` | per-command security limits |
| `visual` | palette, rarity effects, showroom spacing |
| `data` | profile schema, store naming, adapter retry policy when applicable |
| `debug` | Studio-only and diagnostic switches |

## 8. Version compatibility and data quality

Any new field requires a type declaration, default/migration policy, validator, a target phase test and documentation update. Unknown older catalog IDs must be treated as a **migration issue**, not dropped without review. Reject nonfinite floats, fractions where integers expected, cyclic or serialized Instance data. All baseline values are validated with `python tools/validate_spec.py` prior to F1.


---


<!-- SOURCE: docs/12-TRACEABILITY.md -->

# 12 — Requirements Traceability Matrix

A requirement is accepted only if its **implementation, test and runtime/visual evidence** are traceable.

| Requirement | Contract / source | Implementation owner | Gate | Test IDs | Evidence expected |
|---|---|---|---|---|---|
| FR-01: five rarity weights | 02, GameConfig | RollService | F3 | RNG-01, RNG-02 | seeded distribution and normalized weight table |
| FR-02: 50-roll pity | 02 | RollService | F3 | RNG-03, RNG-04 | forced Epic+ at roll 50, reset proof |
| FR-03: 30 items across styles/categories | 11, catalog | FurnitureCatalog | F1 | spec validator | 30 IDs and 6x5 matrix |
| FR-04: 30 unique procedural visuals | 04 | FurnitureFactory | F2 | VIS-01, VIS-02, VIS-03 | real 30-item showroom screenshots + part counts |
| FR-05: inventory unique per item | 11 | Roll/Apartment | F3/F4 | INV-01, INV-02 | UID ownership state checks |
| FR-06: grid placement and rotation | 01, 03 | ApartmentService | F4 | PLC-01..PLC-05 | Studio placement/collision run |
| FR-07: style-affinity price | 02 | CustomerService | F5 | OFR-01, OFR-05 | golden pricing cases |
| FR-08: occupancy penalty | 02 | ApartmentService | F5 | OFR-05 | piecewise boundary checks |
| FR-09: six buyer profiles | 00, 11 | CustomerService | F5 | data validator | six names, preferences and dialogues |
| FR-10: Magnate 30-min mean and ×3 | 02 | CustomerService | F5/F6 | OFR-03 | simulation intervals, cap case |
| FR-11: safe negotiation | 02, 03 | CustomerService | F5 | NEG-01..NEG-03 | patience and replay results |
| FR-12: one-time sale credit/consumption | 01, 03 | EconomyService | F5 | SAL-01..SAL-03 | atomic ledger tests |
| FR-13: 4 upgrades, apartment tier | 02 | EconomyService | F6 | UP-01, UP-02 | capped prices and transition check |
| FR-14: session-locked persistence | 05 | DataService | F6 | DAT-01..DAT-03 | Mock + test server results |
| FR-15: server-authoritative protocol | 03 | RemoteGateway | F3..F6 | RNG-05, PLC-04, NEG-01, SAL-02 | exploit rejection logs |
| FR-16: desktop/mobile usability | 06 | Client controllers | F3..F6 | VIS-04 | actual Studio captures |
| FR-17: 60-minute balancing | 02 | Simulator | F6 | economy report | curve, milestone times, rarity/Magnate distribution |

## Acceptance tracking template

For each requirement row, owner records `implementation path`, `test command`, `test output location`, `E0..E5 evidence classification`, `status`, `blocker` and `reviewer decision`. If runtime is unavailable the result is **NOT RUN**, even when code exists.


---


<!-- SOURCE: docs/13-ENVIRONMENT-SETUP.md -->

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


---


<!-- SOURCE: docs/14-REFERENCE-SOURCES.md -->

# 14 — Technical Source References (checked 2026-10-26)

Prioritize the actual API that is present in the implemented toolchain over tutorial recollections. These references define the engineering assumptions in this package.

## Official Roblox Creator Hub

- [Data stores](https://create.roblox.com/docs/cloud-services/data-stores) — server-only DataStore usage, `UpdateAsync`, Studio API access caveats and datastore limits.
- [Implement player data and purchasing systems](https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing) — session locking motivation, failure modes and safe data lifecycle.
- [Securing the client-server boundary](https://create.roblox.com/docs/scripting/security/client-server-boundary) — authoritative validation and rate limiting.
- [Remote events and callbacks](https://create.roblox.com/docs/scripting/events/remote) — client/server replication contract, argument transport and limitations.
- [RemoteEvent API](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent) — current engine remote-event behavior and throttling.
- [Model API](https://create.roblox.com/docs/reference/engine/classes/Model) — `PrimaryPart`, pivot semantics and hierarchy.
- [Pivot tools](https://create.roblox.com/docs/studio/pivot-tools) — `GetPivot`, `PivotTo` and `PivotOffset`.
- [WorldRoot:GetPartBoundsInBox](https://create.roblox.com/docs/reference/engine/classes/WorldRoot/GetPartBoundsInBox) — optional spatial cross-check; authoritative placement uses grid occupancy first.
- [Material enum](https://create.roblox.com/docs/reference/engine/enums/Material) — confirms `SmoothPlastic`, `Wood`, `Fabric` and `Neon` as Roblox materials.
- [Luau type checking](https://create.roblox.com/docs/luau/type-checking) — strict typing semantics.
- [MicroProfiler](https://create.roblox.com/docs/performance-optimization/microprofiler) — profiling runtime cost in Studio.

## Rojo

- [Rojo v7 project format](https://rojo.space/docs/v7/project-format/) — DataModel tree mapping, `$path`, `name` and project settings.
- [Rojo v7 sync details](https://rojo.space/docs/v7/sync-details/) — mapping `.server.lua(u)` / `.client.lua(u)` / `.lua(u)` and directory conventions. Confirm actual extension rules in installed Rojo version.

## ProfileStore

- [MadStudioRoblox/ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) — source repository; pin version, review license and import path before use.
- [ProfileStore API](https://github.com/MadStudioRoblox/ProfileStore/blob/main/docs/api.md) — `StartSessionAsync`, `Reconcile`, `EndSession`, `.Mock`, session loss hooks and save behavior.

## Engineering caveats

1. Source pages can evolve. Capture a pinned library/CLI commit or version when implementation begins, rather than treating a 2026-10-26 browse as permanent evidence.
2. The original phrase "ProfileService or equivalent" is upgraded to a **ProfileStore-preferred** requirement; adapters must preserve lock semantics.
3. `PrimaryPart` is not required for every static Roblox model, but **this game deliberately requires it** as a stable builder contract for pivot/placement consistency.
4. Studio Mock tests do not establish durable datastore behavior across real servers; run separately against a dedicated test experience.
5. Do not claim that a static Rojo build proves client/server gameplay or UI layout.


---


<!-- SOURCE: docs/15-IMPLEMENTATION-BLUEPRINT.md -->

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


---


<!-- SOURCE: docs/16-ART-REVIEW-RUBRIC.md -->

# 16 — Showroom Art Review Rubric (F2 Visual Approval)

## 1. Why the visual gate is strict

The product differentiates itself partly through visual collection quality. A generator that produces 30 anonymous cubes and valid PrimaryParts is technically complete **but fails the product**. The visual gate is a human product decision, not a linter check.

## 2. Scoring framework (for owner review)

Evaluate every item from 1 to 5 against these six dimensions:

| Criterion | Score 1 | Score 3 | Score 5 |
|---|---|---|---|
| Silhouette | indistinguishable box | category identifiable | instantly recognizable and unique |
| Style identity | arbitrary color swap | some characteristic details | strong distinctive geometry/material language |
| Craftsmanship | clipping/raw intersections | mostly tidy | deliberate edges, clean surfaces, balanced proportions |
| Cohesion | inconsistent scale and materials | broadly matches set | belongs in same premium-toy product family |
| Readability | unclear at gameplay camera | readable close-up | readable at standard room distance |
| Rarity treatment | invisible or noisy | rarity visible | premium treatment with restrained effect cost |

**Proposed F2 sign-off baseline:** no item scores below 3 in any category, each item's mean ≥ 4, and the owner explicitly approves the 30-item lineup. These are *review criteria*, not fabricated evidence that items already meet them.

## 3. All-items review sheet

| Style | Sofa | Bed | Table | Lamp | Decor |
|---|---|---|---|---|---|
| Modern | ☐ | ☐ | ☐ | ☐ | ☐ |
| Gamer | ☐ | ☐ | ☐ | ☐ | ☐ |
| Rustic | ☐ | ☐ | ☐ | ☐ | ☐ |
| Minimalist | ☐ | ☐ | ☐ | ☐ | ☐ |
| Luxury | ☐ | ☐ | ☐ | ☐ | ☐ |
| Cozy | ☐ | ☐ | ☐ | ☐ | ☐ |

A checkbox means **reviewed with Studio output**, not merely built by a script. If any item changes after sign-off, re-run model QA and update the affected visual evidence.

## 4. Rejection patterns

- Same sofa geometry duplicated six times with different materials.
- Floating feet, seat cushions intersecting wrong surfaces, visible root part or geometry sunk below floor.
- Unrealistic scale next to Roblox avatar; sofas too small because meters were confused with studs.
- Legendary glows so strongly it masks its shape; idle effects move the actual placement footprint.
- Excessive parts spent on invisible faces or trim details no one can see.
- Unreadable item labels or showroom lighting that hides one style.

## 5. Required review captures

1. `showroom-all-30.png` — diagonal wide shot with all names/rarities visible as much as practical.
2. `showroom-modern.png`, `showroom-gamer.png`, `showroom-rustic.png`, `showroom-minimalist.png`, `showroom-luxury.png`, `showroom-cozy.png` — five items per style row.
3. `showroom-inspection.txt` — 30 entries with BaseParts, nominal bounds, measured bounds and pivot check.
4. `showroom-runtime-notes.md` — Studio version, execution steps, warnings and whether effects were enabled.

Do not create or label AI concept art as one of these runtime artifacts. When images cannot be captured, report the visual gate as **PENDING** rather than PASS.


---


<!-- SOURCE: docs/17-BALANCE-SIMULATOR-SPEC.md -->

# 17 — Deterministic 60-Minute Economy Simulator Specification (F6)

> **Implementation is scheduled for F6.** This file defines the future test harness and how to interpret results; it is not a claim that a full game simulation has already run.

## 1. Simulation objective

Determine whether core mechanics produce stable, understandable progression during a 3,600-second active session and whether RNG/pity/customer timing match the mathematical specification. Detect inflation, dead-end players, impossible occupancy and upgrade pacing.

**Non-objective:** predict actual Roblox retention or revenue. Those require real user data.

## 2. Engine inputs

- Runtime GameConfig, FurnitureCatalog and CustomerProfiles — never a second manually hardcoded numeric balance table.
- Virtual clock, deterministic seeded RNG, player profile fixture; no live Roblox DataStore calls.
- Explicit policy for player choices; player actions must be deterministic functions of observed state and seed, not a hidden intelligent agent.
- Candidate strategies: `immediate-sale`, `style-focused`, `upgrade-first` — alternative test **policies**, not extra gameplay systems. Report separately.

## 3. Baseline policy description

A proposed trace policy (adjust within the test harness but document changes):

1. If roll affordable and inventory not full, roll at legal cooldown interval.
2. Select available items for the apartment with a preference for the most frequent style in inventory.
3. Place to configured slot/occupancy allowance, using deterministic legal grid positions.
4. List once a minimum sensible furnishing threshold has been reached; if affordability blocks more rolls, list earlier to recover liquidity.
5. Accept an offer that produces more coins than the documented tested threshold, otherwise negotiate within allowed budget and patience; deterministic strategy per run.
6. Spend available coins on the next upgrade according to the policy; save no money on invalid purchases.

**Critical:** a simulated player that always accepts the first offer or always holds out for Magnate produces different curves. Publish the policy verbatim with each report.

## 4. Events and timeseries

At minimum capture:

```csv
seed,timeSeconds,coins,coinsEarned,coinsSpent,rollCount,epicPlusCount,pityForcedCount,inventoryCount,placedCount,occupiedRatio,apartmentTier,luckLevel,rollSpeedLevel,autoRollUnlocked,placementSlotsLevel,offersSeen,salesAccepted,magnateVisits
```

Capture event log with `roll`, `place`, `list`, `offer`, `counter`, `sale`, `upgrade`, `magnate_schedule`, `magnate_visit`. Never generate coins merely to let the simulation proceed silently; if play deadlocks, report the deadlock as a failure case.

## 5. Statistical coverage

- One **fully reproducible trace** for exact event debugging.
- At least **100 independent seeded sessions** per player policy for distributions (allow more if performance permits).
- Expected vs observed rarity frequencies at Luck 0 and selected levels; separate with-pity and no-pity distributions.
- Average Magnate **eligible interarrival** from exponential schedule; separately track on-list offer display delay and variance.
- Medians, p10 and p90 for first sale, Luck L1, RollSpeed L1, auto-roll unlock, first placement slot expansion and apartment tier 2/3 where reached.
- Total coins earned vs spent, median unsold inventory after 60 minutes, invalid command rate and time spent in dead-end states.

## 6. Acceptance without fabricated target numbers

Success is the existence of a **reproducible, checked and interpreted report**, not a predefined profitability claim. Include specific failures, sensitivity tests for occupancy baseline and 3× Magnate, recommendations for configurable tuning and a list of **unvalidated hypotheses**. Any balancing change must be confined to `GameConfig` and rerun all golden tests.

## 7. Report skeleton

```text
Simulation version / commit:
Config hash:
Tool and runtime:
Seed list:
Player policy:
Number of sessions:
1-hour trace file:
Coins over time plot / CSV:
First sale / first upgrade percentile table:
Rarity probability vs observation:
Pity forced count:
Magnate eligible timing vs actual offer timing:
Deadlocks/bugs and reproducible seeds:
Recommendations confined to GameConfig:
Evidence limitations:
```


---

