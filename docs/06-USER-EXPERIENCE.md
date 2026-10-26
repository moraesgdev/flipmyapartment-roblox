# 06 — UI/UX and Player Feedback Contract

## 1. Interface philosophy

The game should feel like a modern, friendly premium Roblox experience, not a database admin panel. Prioritize **one obvious primary action** and responsive animation while preserving clarity: roll, inspect, place, sell. UI is a visual controller over server data, **never an economic authority**.

## 2. Player journeys

**First session:** player sees empty apartment, coin total, roll button, inventory tray. First roll reveals item + rarity + style, invites placement. After at least one placement, `List Apartment` becomes actionable. Offer panel explains style match and occupancy. Sale animation is short and cannot display success before the server acknowledgement.

**Returning player:** load authoritative profile; restore placed furniture after profile validation. Active listing/offers from prior runtime are not restored by default: user begins in editable apartment, with furniture still intact. Auto-roll defaults OFF even if unlocked.

## 3. Desktop screen model

```text
┌─────────────────────────────────────────────────────────────────────┐
│  COINS 2,480  |  Luck Lv.2  |  Roll cooldown  |  UPGRADES           │
├──────────────────┬─────────────────────────────────┬────────────────┤
│ INVENTORY        │  APARTMENT / 3D VIEWPORT        │ BUYER / SALE   │
│ cards, rarity    │  preview grid, placement ghost   │ current offer  │
│ style, filter    │  rotate, blocked cells feedback  │ affinity      │
│                  │                                 │ budget/timer   │
├──────────────────┴─────────────────────────────────┴────────────────┤
│ [ROLL (60)]         [AUTO-ROLL OFF]        [LIST APARTMENT]           │
└─────────────────────────────────────────────────────────────────────┘
```

Mobile adapts to **stacked collapsible trays**: apartment viewport remains largest, inventory becomes bottom sheet, buyer offer becomes a modal or bottom sheet, interaction buttons don't obscure furniture. Avoid intricate drag precision as the only input method; support tap-to-select / tap-to-place and touch rotation button.

## 4. Required screens/panels

| Component | State | Required feedback |
|---|---|---|
| Roll button | ready, cooldown, insufficient funds, inventory full, loading | server price and cooldown; authoritative errors |
| Reveal | pending, returned rarity/item, exceptional tier | rarity color, name, sound/VFX; no fake pre-drawn reward |
| Inventory | 0..cap items, selected item UID | style/category/rarity, placement affordance |
| Placement | valid ghost, blocked ghost, rotation, cancel | green/readable valid cue vs red/readable error, grid snap |
| Apartment info | tier, available slots, occupied ratio | number placed and capacity, listing readiness |
| Buyer offer | style identity, amount, timer, current state | style affinity %, occupancy factor, buyer phrase |
| Negotiation | counter amount bounded, patience, countdown | acceptance/rejection/exit, no infinite retries |
| Upgrades | current level/cost/cap, auto unlock | server-confirmed purchase, no negative balance |
| Save/loading | loading, retry, unavailable | safe blocking state, not a false "saving complete" badge |

## 5. Visual interaction timing

Use mild easing and short animations; maintain input responsiveness. Roll reveal can use rarity anticipation effects, but the actual result is returned by the server and cannot be selected by client animation state. Epic uses restrained Neon; Legendary can briefly amplify particle/light effect within performance budget. Animations should be cancellable/skip-safe for low-power devices and should never call the roll endpoint a second time on animation completion.

## 6. Camera and placement controls

Desktop: click to select ghost target, `R` rotates by 90°, click to commit, `Esc` cancels. Mobile: tap to preview/commit, one clear rotate button, cancel button. Camera uses bounded orbit/pan/zoom without entering walls or exposing other players' areas. Mouse/touch raycasts only choose tentative grid coordinates; server validates final integer cellX/cellZ and quarterTurns. On server rejection, return same UID to selection state and display the error; do not duplicate visual copies.

## 7. Quality and accessibility

- Never rely on red/green alone: icons, words and outline styles distinguish valid and invalid.
- Strong contrast in title/subtitle and critical currency buttons; rounded surfaces don't reduce legibility.
- Render a rarity name in text in addition to color.
- Respect locale (initial UI text may be English; localization-ready keys recommended, not full localization system in MVP).
- Avoid proximity-only controls, tiny touch targets and hover-only explanations.
- Buyer dialogue is fixed authored text from customer profiles, not an unmoderated chat surface.

## 8. Review proof

Capture actual Studio screenshots of desktop and emulated mobile views. Show ready/blocked roll, selected placement, full slots, one normal offer, Magnate offer and successful sale confirmation. Record whether the screenshot is a mocked UI shell or connected to functioning server logic.
