# 10 — Architecture Decisions, Assumptions & Risk Register

## 1. Recorded decisions

| ID | Decision | Why | Implication |
|---|---|---|---|
| ADR-001 | Server authoritative, Rojo, typed Luau | prevents client economy forgery and supports repo review | more server validation/tests |
| ADR-002 | Count-based affinity, pity at 50, furniture consumed | keeps product mechanics faithful and blocks infinite resales | count-based cheap decor may skew offers; monitor |
| ADR-003 | ProfileStore on F6 | session ownership and autosave are nontrivial | avoid duplicate save scheduler |
| A-004 | One current apartment; `placementSlots` = placed items | resolves ambiguous phrase without multi-apartment creep | larger apartments unlock by tier |
| A-005 | Six buyer profiles, Magnate owns Luxury taste | exactly six buyers and six styles | ordinary Luxury demand is less frequent |
| A-006 | Dimensions in meters × global scale | real Roblox avatar proportions | map grid and 3D footprints consistently |
| A-007 | Buyer budget caps after Magnate ×3 | economically safe and honest | 3× not unconditional in all states |
| A-008 | Studio Mock prior to F6 persistence | phases remain independently testable | cannot publish prior to F6 |

## 2. Risk register

| Risk | Probability | Impact | Detection | Mitigation / owner decision |
|---|---|---|---|---|
| R01: inflation from rare items or Magnate | medium | high | simulation sale yield/time series | adjust costs/budget in GameConfig only, rerun 60-min test |
| R02: players cannot reach ideal occupancy early | high | medium | floor ratio distribution at starting slots | adjust idealFrom, floor tier, or slot economy after evidence |
| R03: style count can be gamed by low-value decor | medium | medium | golden tests: one expensive wrong-style + cheap matching | preserve requested formula for MVP; revisit only with approval |
| R04: Luxury has only rare specialist customer | high | medium | profit by style in simulation | document tension; consider future profile mix only outside frozen scope |
| R05: 30 procedural models look identical | medium | high | all-item showroom screenshots, owner visual gate | enforce unique silhouette matrix and visual QA |
| R06: part budget but mobile FPS unstable | medium | high | Studio device emulation/performance test | reduce lights/effects, shared primitive complexity |
| R07: session race/duplicate credit | medium | critical | concurrency and 2-server tests | authoritative revision + ProfileStore + single mutation |
| R08: autosave loss window perceived as corruption | medium | high | crash/rejoin reliability test | coherent whole-profile snapshots; document unavoidable recent unsaved progress window |
| R09: client/server UI divergence | medium | medium | high-latency commands/rollback test | versioned snapshots + pending UI states |
| R10: unavailable Studio execution in agent environment | high | medium | evidence matrix E4 NOT RUN | manual QA instructions; do not claim complete gate |
| R11: source and config keys drift | medium | high | validation script + F1 Luau typed tests | canonical config and ID references |

## 3. Open product decisions (not blockers for F1)

**No questions required to start.** The current baseline resolves sensible assumptions. Owner review may change only after observing concrete evidence:

- Whether the Magnate should use a different customer preference in future versions (frozen for MVP).
- Whether affinity should eventually become value-weighted instead of unit-weighted (frozen count-based for MVP).
- Whether the best occupancy interval should change after F6 simulation.
- Whether showroom art/brand palettes satisfy creative direction (explicit F2 owner approval).

## 4. Decision discipline

Every new ADR documents: context, available options, decision, positive/negative consequences, security impact, reversibility, test/evidence needed, and phase approval. Do not silently drift assumptions because implementation became inconvenient.
