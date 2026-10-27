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
| `remoteLimits` | per-command security limits (incl. `syncPerSecond`), `requestIdCacheSize`, `clientAckTimeoutSeconds` |
| `visual` | style palettes; rarity language (`rarityColors`, `neonMaxPartsByRarity`, `gamerStyleNeonBonusParts`, `rarityEffects`, Legendary idle); Gamer RGB cycle; metal/glass reflectance; scene `lighting`; showroom layout (spacing, origin, floor/podium colors, podium size, label size); builder QA bounds tolerance and minimum fill. See ADR-0006 |
| `data` | profile schema, store naming, adapter retry policy when applicable |
| `debug` | Studio-only and diagnostic switches; `studioEphemeralStartCoins` (Studio + pre-F6 ephemeral profiles only, ADR-0007) |

## 8. Version compatibility and data quality

Any new field requires a type declaration, default/migration policy, validator, a target phase test and documentation update. Unknown older catalog IDs must be treated as a **migration issue**, not dropped without review. Reject nonfinite floats, fractions where integers expected, cyclic or serialized Instance data. All baseline values are validated with `python tools/validate_spec.py` prior to F1.
