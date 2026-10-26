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
