# ADR-002 — Pity Guarantee, Style Offers and Furniture Consumption

- **Status:** Accepted for MVP design
- **Date:** 2026-10-26
- **Scope:** F3, F5, F6

## Context

The initial game brief defined rarity rates, a 50-roll pity, style-sensitive pricing and apartment sales, without specifying how inventory is removed or how rarity weights respond to Luck. These omissions can produce inconsistent RNG or infinite resale profit.

## Decision

- Pity guarantees Epic+ on the **50th consecutive roll without Epic+**; invalid rolls do not count; early Epic/Legendary resets streak.
- Luck uses a tier-rank-based normalized weight adjustment configured in GameConfig; base zero-luck chances remain exactly 60/25/10/4/1.
- Style affinity is based on matching item **count**, not value; occupancy is a continuous piecewise cell-area function.
- Magnate arrival uses active-play exponential waiting with 1,800-second mean, not rolls/listings; special ×3 is applied before buyer budget cap.
- Counteroffers are bounded and non-idempotent RNG is protected against request replay.
- On a completed sale, **all placed furniture UIDs are consumed**, while the unplaced inventory remains. Sale debit/credit/state mutation is atomic and non-yielding.

## Rejected alternatives

Guaranteed Magnate exactly every 30 min (not stochastic); per-listing rare customer roll (click farming); no furniture consumption (unbounded sell same set forever); increasing rarity weights without renormalization (invalid probabilities); value-weighted affinity (contradicts brief); multiple active apartments (beyond scope).

## Consequences and risks

Luxury buyers are intentionally rare; count-based affinity can reward cheap matching items. Starting capacity and occupancy thresholds may not balance well. Quantify through F6 deterministic simulation and owner-approved tuning, not hidden formula changes.

## Verification

RNG-01..05, OFR-01..06, NEG-01..03, SAL-01..03 and 60-minute simulation.
