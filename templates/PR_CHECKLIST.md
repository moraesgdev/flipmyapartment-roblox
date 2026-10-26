# Pull Request Review — Flip My Apartment

## Scope and controls

- [ ] Changes implement only the approved phase.
- [ ] No pets, trading, quests, monetization, multi-apartment ownership or other new systems.
- [ ] Any decision change has a new or updated ADR.
- [ ] `--!strict` and English code names/comments used in all new Luau source files.
- [ ] All tunable numbers remain in GameConfig; no duplicated prices/budgets in catalog/profile.

## Architecture and security

- [ ] Client cannot submit authoritative balances, RNG, prices, budget or arbitrary CFrame.
- [ ] Packet types, enums, sizes and ranges validated server-side.
- [ ] Rate limits, ownership and `stateRevision`/offer idempotency proven.
- [ ] Economic transitions cannot yield halfway; repeated request cannot pay twice.
- [ ] Data/session errors cannot create empty replacement profile.
- [ ] Per-player event/timer resources cleaned on disconnect.

## Quality and visual

- [ ] Validator, formatter, linter/typecheck and relevant tests run (or NOT RUN with reason).
- [ ] Real Studio tests performed for current phase (or NOT RUN with manual reproduction path).
- [ ] 30 models and showroom approved by owner if F2.
- [ ] Part budgets, pivot and bounding checks attached when changing procedural models.
- [ ] Mobile/desktop UX screenshots where relevant.
- [ ] P0/P1 bugs resolved or marked as blockers; no fabricated evidence.
- [ ] Phase report and evidence ledger attached; no automatic next-phase work.
