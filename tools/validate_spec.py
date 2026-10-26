#!/usr/bin/env python3
"""Validate ONLY the design-package JSON/Markdown contracts, NOT Roblox runtime."""

from __future__ import annotations

import json
import math
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
STYLES = ("Modern", "Gamer", "Rustic", "Minimalist", "Luxury", "Cozy")
CATEGORIES = ("Sofa", "Bed", "Table", "Lamp", "Decor")
RARITIES = ("Common", "Uncommon", "Rare", "Epic", "Legendary")
EXPECTED_WEIGHTS = {"Common": 60, "Uncommon": 25, "Rare": 10, "Epic": 4, "Legendary": 1}
CHECKS = 0


def check(condition: bool, description: str) -> None:
    global CHECKS
    if not condition:
        raise AssertionError(f"FAIL: {description}")
    CHECKS += 1
    print(f"PASS {CHECKS:02d} | {description}")


def load(filename: str):
    return json.loads((DATA / filename).read_text(encoding="utf-8"))


def finite_positive(value: object, *, allow_zero: bool = False) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value) and (value >= 0 if allow_zero else value > 0)


def normalized_probs(cfg, level: int):
    rarity = cfg["rarity"]
    factor = 1 + rarity["luckBonusPerLevel"] * level
    weights = {
        r: rarity["weights"][r] * factor ** (rarity["tierRank"][r] * rarity["luckTierExponentStep"])
        for r in RARITIES
    }
    total = sum(weights.values())
    return {r: weights[r] / total for r in RARITIES}


def occupancy(cfg, x: float) -> float:
    g = cfg["occupancy"]
    if x < g["idealFromRatio"]:
        return g["minimumFactor"] + (1 - g["minimumFactor"]) * x / g["idealFromRatio"]
    if x <= g["idealToRatio"]:
        return 1.0
    if x <= g["maxRatio"]:
        return 1 - (1 - g["overcrowdedFactor"]) * (x - g["idealToRatio"]) / (g["maxRatio"] - g["idealToRatio"])
    raise ValueError("Overcrowded placement is forbidden")


def main() -> None:
    cfg = load("game-config.seed.json")
    catalog = load("furniture-catalog.seed.json")
    customers = load("customer-profiles.seed.json")
    project = json.loads((ROOT / "default.project.json").read_text(encoding="utf-8"))

    check(cfg["schemaVersion"] == 1 and cfg["data"]["profileSchemaVersion"] == 1, "Seed and profile schema v1")
    check(len(catalog) == len(STYLES) * len(CATEGORIES) == 30, "Exactly 30 catalog entries")
    ids = [x["id"] for x in catalog]
    check(len(set(ids)) == 30, "Furniture IDs unique")
    check(set((x["style"], x["category"]) for x in catalog) == {(s, c) for s in STYLES for c in CATEGORIES}, "Every style-category combination exists exactly once")
    check(all(x["rarity"] in RARITIES for x in catalog) and set(x["rarity"] for x in catalog) == set(RARITIES), "All five rarities exist and are covered")
    check(all(x["builderId"] == x["id"] and len(x["visualBrief"]) >= 20 for x in catalog), "Dedicated visual builder IDs and nontrivial briefs")
    check(set(cfg["furnitureBaseValues"]) == set(ids), "GameConfig price keys exactly equal catalog IDs")
    check(all(isinstance(v, int) and v > 0 for v in cfg["furnitureBaseValues"].values()), "Furniture base values are positive integers")
    check(len(customers) == 6 and len(set(x["id"] for x in customers)) == 6, "Exactly six unique buyer profiles")
    check(set(x["preferredStyle"] for x in customers) == set(STYLES), "Every style has exactly one preferred buyer")
    check(sum(x["rare"] for x in customers) == 1 and next(x["id"] for x in customers if x["rare"]) == "magnate", "Exactly one rare buyer: the Magnate")
    check(set(cfg["customers"]["settingsById"]) == {x["id"] for x in customers}, "Every buyer resolves its numeric settings in GameConfig")
    check(all(len(x["dialogue"].strip()) > 10 for x in customers), "All buyers have authored dialogue")
    check(all(0 < x["budgetMin"] <= x["budgetMax"] and isinstance(x["patience"], int) and x["patience"] > 0 for x in cfg["customers"]["settingsById"].values()), "Buyer budgets and patience valid")
    check(cfg["rarity"]["weights"] == EXPECTED_WEIGHTS and sum(cfg["rarity"]["weights"].values()) == 100, "Baseline rarity weights exactly 60/25/10/4/1")
    check(finite_positive(cfg["rarity"]["randomUnitEpsilon"]) and cfg["rarity"]["randomUnitEpsilon"] < 0.01, "RNG unit interval has configurable nonzero epsilon")
    check(cfg["rarity"]["tierRank"] == {r: i for i, r in enumerate(RARITIES)} and finite_positive(cfg["rarity"]["luckTierExponentStep"]), "Rarity ranks and Luck exponent valid")
    check(cfg["rarity"]["pityThreshold"] == 50 and cfg["rarity"]["pityEligible"] == ["Epic", "Legendary"], "Pity guarantees Epic+ at roll 50")
    p0 = normalized_probs(cfg, 0)
    check(all(math.isclose(p0[r], EXPECTED_WEIGHTS[r] / 100, abs_tol=1e-12) for r in RARITIES), "Level-zero probabilities exactly match base weights")
    probs = [normalized_probs(cfg, lv) for lv in (0, 5, 15)]
    check(all(math.isclose(sum(p.values()), 1, abs_tol=1e-12) for p in probs), "Every Luck level normalized to 100%")
    check(probs[0]["Epic"] + probs[0]["Legendary"] < probs[1]["Epic"] + probs[1]["Legendary"] < probs[2]["Epic"] + probs[2]["Legendary"], "Luck improves Epic+ chance monotonically")
    check(set(cfg["visual"]["colorsByStyle"]) == set(STYLES) and all(len(v) == 4 and all(re.fullmatch(r"#[0-9A-Fa-f]{6}", c) for c in v) for v in cfg["visual"]["colorsByStyle"].values()), "All six styles have four valid color hex codes")
    part_budget = cfg["placement"]["partBudgetByRarity"]
    check([part_budget[r] for r in RARITIES] == [40, 45, 55, 65, 80], "All rarity part budgets match 40..80")
    check(set(cfg["placement"]["dimensionMetersByCategory"]) == set(CATEGORIES) and all(len(d) == 3 and all(finite_positive(a) for a in d) for d in cfg["placement"]["dimensionMetersByCategory"].values()), "Dimensions and categories are valid meters")
    check(cfg["placement"]["studsPerMeter"] > 0 and cfg["placement"]["gridSizeStuds"] > 0 and cfg["placement"]["studsPerMeter"] == 3, "Physical conversion and grid resolution valid")
    tiers = cfg["placement"]["apartmentTiers"]
    check([t["tier"] for t in tiers] == [1, 2, 3] and tiers[0]["unlockCost"] == 0 and all(t["widthStuds"] / cfg["placement"]["gridSizeStuds"] % 1 == 0 and t["depthStuds"] / cfg["placement"]["gridSizeStuds"] % 1 == 0 for t in tiers), "Apartment tiers and grid alignment valid")
    occ = cfg["occupancy"]
    check(0 < occ["idealFromRatio"] < occ["idealToRatio"] < occ["maxRatio"] <= 1 and 0 < occ["minimumFactor"] <= 1 and 0 < occ["overcrowdedFactor"] <= 1, "Occupancy curve breakpoints strictly increasing")
    check(math.isclose(occupancy(cfg, 0), occ["minimumFactor"]) and math.isclose(occupancy(cfg, occ["idealFromRatio"]), 1) and math.isclose(occupancy(cfg, occ["idealToRatio"]), 1) and math.isclose(occupancy(cfg, occ["maxRatio"]), occ["overcrowdedFactor"]), "Occupancy formula continuous at all knots")
    o = cfg["offers"]
    sample = math.floor(1000 * (o["styleBaseMultiplier"] + o["styleAffinityMultiplier"] * 0.75) * 1 * 1)
    check(sample == 1200 and o["randomMin"] == 0.9 and o["randomMax"] == 1.1 and o["magnateMultiplier"] == 3, "Offer golden case and random/Magnate limits preserved")
    check(o["magnateMeanActivePlaySeconds"] == 1800 and o["maxCounterRatio"] >= 1, "30-min mean Magnate and bounded counteroffers")
    check(cfg["currency"]["startCoins"] >= cfg["currency"]["rollCost"] > 0 and cfg["currency"]["maxCoins"] > cfg["currency"]["startCoins"], "Onboarding can afford a roll")
    upgrades = cfg["upgrades"]
    check(set(upgrades) == {"luck", "rollSpeed", "autoRoll", "placementSlots"}, "Exactly four upgrade types")
    check(cfg["placement"]["maxPlacementSlotsInitial"] + upgrades["placementSlots"]["slotsPerLevel"] * upgrades["placementSlots"]["maxLevel"] <= cfg["placement"]["maxPlacementSlots"], "Placement slot progression stays within cap")
    check(cfg["rolling"]["baseCooldownSeconds"] - upgrades["rollSpeed"]["maxLevel"] * cfg["rolling"]["cooldownReductionPerSpeedLevelSeconds"] <= cfg["rolling"]["minCooldownSeconds"] + 1e-9, "Roll speed can reach its defined minimum")
    check(cfg["remoteLimits"]["burstMultiplier"] > 0, "Remote token bucket burst multiplier valid")
    check(cfg["data"]["storeName"] != cfg["data"]["developerTestStoreName"] and cfg["debug"]["mockDataStoreInStudio"], "Production and dev store names isolated; Studio mock default")
    check(project["tree"]["$className"] == "DataModel" and project["tree"]["ReplicatedStorage"]["Shared"]["$path"] == "src/shared" and project["tree"]["ServerScriptService"]["GameServer"]["$path"] == "src/server" and project["tree"]["StarterPlayer"]["StarterPlayerScripts"]["GameClient"]["$path"] == "src/client", "Rojo source mapping matches architecture")
    check(all((ROOT / path).is_dir() for path in ("src/shared", "src/server", "src/client")), "Rojo mapped source directories exist")
    expected = [
        "README.md", "AGENTS.md", "CLAUDE.md", "PROMPT_MESTRE.md", "PROMPT_PARA_COPIAR_PTBR.md",
        "docs/00-PRODUCT-AND-SCOPE.md", "docs/01-ARCHITECTURE.md", "docs/02-GAMEPLAY-AND-BALANCE.md",
        "docs/03-NETWORK-AND-SECURITY.md", "docs/04-PROCEDURAL-ART-AND-SHOWROOM.md",
        "docs/05-PERSISTENCE.md", "docs/06-USER-EXPERIENCE.md", "docs/07-PHASE-GATES.md",
        "docs/08-QA-AND-EVIDENCE.md", "docs/09-WORKFLOW-AND-RELEASE.md",
        "docs/10-DECISIONS-AND-RISKS.md", "docs/11-DATA-DICTIONARY.md",
        "docs/12-TRACEABILITY.md", "docs/13-ENVIRONMENT-SETUP.md", "docs/14-REFERENCE-SOURCES.md",
        "docs/15-IMPLEMENTATION-BLUEPRINT.md", "docs/16-ART-REVIEW-RUBRIC.md", "docs/17-BALANCE-SIMULATOR-SPEC.md",
    ]
    check(all((ROOT / name).is_file() for name in expected), "All primary instruction and architecture documents present")

    print("\n--- DESIGN VALIDATION RESULT ---")
    print(f"PASS: {CHECKS} specification checks")
    print("Catalog:", Counter(x["rarity"] for x in catalog))
    print("Luck probabilities (base / level5 / level15):")
    for level, p in zip((0, 5, 15), probs):
        print(f" L{level:02d}: " + ", ".join(f"{r}={p[r]*100:.2f}%" for r in RARITIES))
    print("EVIDENCE LIMIT: validates seed JSON, reference equations and paths only; no Luau/Roblox Studio runtime tested.")


if __name__ == "__main__":
    main()
