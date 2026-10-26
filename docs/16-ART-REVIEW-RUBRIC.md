# 16 — Showroom Art Review Rubric (F2 Visual Approval)

## 1. Why the visual gate is strict

The product differentiates itself partly through visual collection quality. A generator that produces 30 anonymous cubes and valid PrimaryParts is technically complete **but fails the product**. The visual gate is a human product decision, not a linter check.

## 2. Scoring framework (for owner review)

Evaluate every item from 1 to 5 against these six dimensions:

| Criterion | Score 1 | Score 3 | Score 5 |
|---|---|---|---|
| Silhouette | indistinguishable box | category identifiable | instantly recognizable and unique |
| Style identity | arbitrary color swap | some characteristic details | strong distinctive geometry/material language |
| Craftsmanship | clipping/raw intersections | mostly tidy | deliberate edges, clean surfaces, balanced proportions |
| Cohesion | inconsistent scale and materials | broadly matches set | belongs in same premium-toy product family |
| Readability | unclear at gameplay camera | readable close-up | readable at standard room distance |
| Rarity treatment | invisible or noisy | rarity visible | premium treatment with restrained effect cost |

**Proposed F2 sign-off baseline:** no item scores below 3 in any category, each item's mean ≥ 4, and the owner explicitly approves the 30-item lineup. These are *review criteria*, not fabricated evidence that items already meet them.

## 3. All-items review sheet

| Style | Sofa | Bed | Table | Lamp | Decor |
|---|---|---|---|---|---|
| Modern | ☐ | ☐ | ☐ | ☐ | ☐ |
| Gamer | ☐ | ☐ | ☐ | ☐ | ☐ |
| Rustic | ☐ | ☐ | ☐ | ☐ | ☐ |
| Minimalist | ☐ | ☐ | ☐ | ☐ | ☐ |
| Luxury | ☐ | ☐ | ☐ | ☐ | ☐ |
| Cozy | ☐ | ☐ | ☐ | ☐ | ☐ |

A checkbox means **reviewed with Studio output**, not merely built by a script. If any item changes after sign-off, re-run model QA and update the affected visual evidence.

## 4. Rejection patterns

- Same sofa geometry duplicated six times with different materials.
- Floating feet, seat cushions intersecting wrong surfaces, visible root part or geometry sunk below floor.
- Unrealistic scale next to Roblox avatar; sofas too small because meters were confused with studs.
- Legendary glows so strongly it masks its shape; idle effects move the actual placement footprint.
- Excessive parts spent on invisible faces or trim details no one can see.
- Unreadable item labels or showroom lighting that hides one style.

## 5. Required review captures

1. `showroom-all-30.png` — diagonal wide shot with all names/rarities visible as much as practical.
2. `showroom-modern.png`, `showroom-gamer.png`, `showroom-rustic.png`, `showroom-minimalist.png`, `showroom-luxury.png`, `showroom-cozy.png` — five items per style row.
3. `showroom-inspection.txt` — 30 entries with BaseParts, nominal bounds, measured bounds and pivot check.
4. `showroom-runtime-notes.md` — Studio version, execution steps, warnings and whether effects were enabled.

Do not create or label AI concept art as one of these runtime artifacts. When images cannot be captured, report the visual gate as **PENDING** rather than PASS.
