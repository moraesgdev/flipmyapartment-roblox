# 12 — Requirements Traceability Matrix

A requirement is accepted only if its **implementation, test and runtime/visual evidence** are traceable.

| Requirement | Contract / source | Implementation owner | Gate | Test IDs | Evidence expected |
|---|---|---|---|---|---|
| FR-01: five rarity weights | 02, GameConfig | RollService | F3 | RNG-01, RNG-02 | seeded distribution and normalized weight table |
| FR-02: 50-roll pity | 02 | RollService | F3 | RNG-03, RNG-04 | forced Epic+ at roll 50, reset proof |
| FR-03: 30 items across styles/categories | 11, catalog | FurnitureCatalog | F1 | spec validator | 30 IDs and 6x5 matrix |
| FR-04: 30 unique procedural visuals | 04 | FurnitureFactory | F2 | VIS-01, VIS-02, VIS-03 | real 30-item showroom screenshots + part counts |
| FR-05: inventory unique per item | 11 | Roll/Apartment | F3/F4 | INV-01, INV-02 | UID ownership state checks |
| FR-06: grid placement and rotation | 01, 03 | ApartmentService | F4 | PLC-01..PLC-05 | Studio placement/collision run |
| FR-07: style-affinity price | 02 | CustomerService | F5 | OFR-01, OFR-05 | golden pricing cases |
| FR-08: occupancy penalty | 02 | ApartmentService | F5 | OFR-05 | piecewise boundary checks |
| FR-09: six buyer profiles | 00, 11 | CustomerService | F5 | data validator | six names, preferences and dialogues |
| FR-10: Magnate 30-min mean and ×3 | 02 | CustomerService | F5/F6 | OFR-03 | simulation intervals, cap case |
| FR-11: safe negotiation | 02, 03 | CustomerService | F5 | NEG-01..NEG-03 | patience and replay results |
| FR-12: one-time sale credit/consumption | 01, 03 | EconomyService | F5 | SAL-01..SAL-03 | atomic ledger tests |
| FR-13: 4 upgrades, apartment tier | 02 | EconomyService | F6 | UP-01, UP-02 | capped prices and transition check |
| FR-14: session-locked persistence | 05 | DataService | F6 | DAT-01..DAT-03 | Mock + test server results |
| FR-15: server-authoritative protocol | 03 | RemoteGateway | F3..F6 | RNG-05, PLC-04, NEG-01, SAL-02 | exploit rejection logs |
| FR-16: desktop/mobile usability | 06 | Client controllers | F3..F6 | VIS-04 | actual Studio captures |
| FR-17: 60-minute balancing | 02 | Simulator | F6 | economy report | curve, milestone times, rarity/Magnate distribution |

## Acceptance tracking template

For each requirement row, owner records `implementation path`, `test command`, `test output location`, `E0..E5 evidence classification`, `status`, `blocker` and `reviewer decision`. If runtime is unavailable the result is **NOT RUN**, even when code exists.
