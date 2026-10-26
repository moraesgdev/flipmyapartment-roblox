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
