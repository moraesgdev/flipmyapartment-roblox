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
