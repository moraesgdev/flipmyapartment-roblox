# F5 report: buyers, offers, negotiation and sale

## Delivered

- `OfferMath` (pure): affinity by units, occupancy factor (continuous,
  refuses overcrowding), quote with U(0.9, 1.1), Magnate ×3 capped by
  budget, counter bounds (offer ≤ counter ≤ min(budget, offer × 1.35)),
  acceptance `clamp(1 − 2·(c/o − 1), 0.1, 1)`, exponential Magnate delay.
- `CustomerService`: EDITING → LISTED → OFFER_ACTIVE state machine, buyer
  arrival, expiry, decline, patience, Magnate clock (ADR-0010).
- `EconomyService.settleSale`: one atomic mutation consumes the listed UIDs
  and credits once (capped at `maxCoins`).
- Router: LIST / ACCEPT / DECLINE / COUNTER; snapshot carries a sanitized
  `offer` (no budget).
- Client: SELL/UNLIST button, offer panel (buyer, amount, match/space
  breakdown, countdown, patience, +10/+20/+30% counters, accept/decline),
  sale toast.

## Verification

| Check | Result |
| --- | --- |
| `lune run tests/run.luau` | 100 passed, 0 failed (18 new F5 tests) |
| StyLua / Selene | clean |
| luau-lsp strict analyze | 0 errors |
| `rojo build` | OK |

Notable tests: golden 1000 × 0.75 affinity → 1200; Magnate 3600 / capped
3000; replayed and concurrent ACCEPT pay once; forged/expired offer ids
never pay; invalid counters keep patience; mean Magnate delay within 2 %
over 100k draws.

## Not verified

- Not opened in Studio: panel layout, phone scaling, the Magnate stroke and
  the end-to-end listing loop are unverified on a device.
- Buyer NPCs/visits are not rendered (offers are UI only).
- Profiles remain ephemeral until F6 (Magnate progress not saved across
  servers yet).
