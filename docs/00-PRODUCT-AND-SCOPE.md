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
