# ADR-0010: LIST toggles unlisting; Magnate clock lives in memory

- Status: Accepted
- Date: 2026-10-26
- Phase: F5

## Context

The protocol has no `UNLIST` command, but a player who lists by mistake must
be able to edit again. The Magnate visit is driven by an exponential clock of
*active play* seconds (docs/02 §6); writing the profile every tick would burn
revisions and, from F6, DataStore budget.

## Decision

1. `LIST` while `LISTED` with no active offer unlists (back to `EDITING`).
   With an offer on screen it is `STALE_STATE`: the player must accept or
   decline first. Each new listing restarts the buyer wait, so spam cannot
   produce buyers faster.
2. The Magnate countdown is held in `CustomerService` memory and only written
   to the profile when it flips `pendingVisit` (one pending visit max), when a
   Magnate offer consumes it (next interval drawn), and when the session is
   untracked (player leaves). No offline progress.
3. While listed, `PLACE`/`REMOVE` return `STALE_STATE`; a sale consumes exactly
   the UIDs snapshotted at listing time.

## Alternatives

- New `UNLIST` command: one more remote surface and payload schema for the
  same transition.
- Persisting the countdown every tick: needless revisions and write load.

## Consequences

- A server crash can lose up to one session of Magnate progress (accepted:
  F6 autosave narrows it).
- The client shows `UNLIST` on the SELL button while listed.
