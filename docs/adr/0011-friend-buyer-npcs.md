# ADR-0011: Buyers arrive as the owner's friends (NPC avatars)

- Status: Accepted
- Date: 2026-10-26

## Context

The owner rejected offers popping up as a screen panel: buyers must walk in
and make the offer in the world. The chosen hook is that buyers look like the
player's Roblox friends.

## Decision

- `CustomerService` adds a walk-in phase: an offer has `arrivesAt =
  created + offers.buyerWalkInSeconds` and `expiresAt = arrivesAt +
  offerExpireSeconds`. ACCEPT/DECLINE/COUNTER before arrival are
  `STALE_STATE`. The rule is clock-based, so it stays deterministic and
  testable; the NPC's physical walk is presentation and may finish a bit
  early or late.
- `World/BuyerNpcs` (server) mirrors each offer with an R15 avatar built from
  a random friend's `HumanoidDescription` (`Players:GetFriendsAsync`, fetched
  once per join, max 50). Any failure falls back to a default avatar with the
  buyer persona name. It walks door → 2 placed items (😍 if the item matches
  the buyer's style, 😐 otherwise) → next to the owner, then leaves on
  sale/decline/expiry.
- The client decorates NPCs from model attributes (`npcName`, `say`) and opens
  a small deal card when its own buyer arrives. The budget never leaves the
  server.

## Alternatives

- Client-only NPCs: other players would not see buyers visit.
- Gate the offer on the NPC's actual arrival: ties economy timing to physics
  and blocked paths.

## Consequences

- Friend display names and avatars appear in a shared server; this is public
  Roblox data, but the NPC never claims to *be* the friend in dialogue.
- `GetFriendsAsync`/`GetHumanoidDescriptionFromUserId` are web calls: they
  may fail or be slow; the fallback avatar covers it.
