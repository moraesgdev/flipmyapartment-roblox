"""Minimalist: continuous soft surfaces, negative space, few strong lines.
Palette: body = off-white, secondary = greige, highlight = charcoal, contrast = oak.
Axes: X = width, -Y = front, Z = up; origin at the floor-contact center."""

from __future__ import annotations

import math

from .lib import Kit

rad = math.radians


def minimalist_sofa(kit: Kit):
    """Cloud Line Sofa: one continuous rounded body floating on a recessed oak plinth."""
    W, D = kit.W, kit.D
    plinth = kit.slot("plinth", "contrast", "Wood")
    body = kit.slot("body", "body", "Fabric")
    seat = kit.slot("seat", "secondary", "Fabric")
    plinth_h = 0.18
    kit.box(plinth, (W - 0.7, D - 0.7, plinth_h), (0, 0, plinth_h / 2), bevel=0.03)
    kit.cushion(body, (W - 1.0, D, 0.75), (0, 0, plinth_h + 0.375), puff=0.35)
    kit.cushion(body, (W - 1.0, 0.55, 1.5), (0, D / 2 - 0.275, plinth_h + 0.6 + 0.6), puff=0.45)
    for side in (-1, 1):
        kit.cushion(body, (0.62, D, 1.1), (side * (W / 2 - 0.31), 0, plinth_h + 0.55), puff=0.5)
    kit.cushion(seat, (W - 1.3, D - 0.75, 0.32), (0, -0.2, plinth_h + 0.75 + 0.12), puff=0.3)


def minimalist_bed(kit: Kit):
    """Zen Platform: extra-low oak platform with one strong charcoal edge line (Uncommon)."""
    W, D = kit.W, kit.D
    oak = kit.slot("oak", "contrast", "WoodPlanks")
    line = kit.slot("line", "highlight", "SmoothPlastic")
    linen = kit.slot("linen", "body", "Fabric")
    throw = kit.slot("throw", "secondary", "Fabric")
    kit.box(oak, (W, D, 0.3), (0, 0, 0.15), bevel=0.03)
    for y in (-D / 2 - 0.03, D / 2 + 0.03):
        kit.box(line, (W, 0.06, 0.06), (0, y, 0.27), bevel=0.01)
    kit.cushion(linen, (W - 0.9, D - 0.6, 0.4), (0.2, 0, 0.5), puff=0.18)
    kit.box(line, (0.14, D - 0.2, 1.5), (-W / 2 + 0.07, 0, 0.3 + 0.75), bevel=0.03)
    for y in (-D / 4 + 0.05, D / 4 - 0.05):
        kit.cushion(linen, (0.62, D / 2 - 0.55, 0.2), (-W / 2 + 0.85, y, 0.8), puff=0.45)
    kit.cushion(throw, (0.9, D - 0.6, 0.12), (W / 2 - 0.9, 0, 0.77), puff=0.45)


def minimalist_table(kit: Kit):
    """Taper Table: razor-thin rounded oak top on tapered round legs."""
    W, D, H = kit.W, kit.D, kit.H
    oak = kit.slot("oak", "contrast", "Wood")
    vase = kit.slot("vase", "body", "SmoothPlastic")
    top_h = 0.08
    kit.box(oak, (W - D, D, top_h), (0, 0, H - top_h / 2), bevel=0.02)
    for side in (-1, 1):
        kit.cylinder(oak, D / 2, top_h, (side * (W / 2 - D / 2), 0, H - top_h / 2), bevel=0.02, vertices=48)
    leg_h = H - top_h
    for sx in (-1, 1):
        for sy in (-1, 1):
            kit.cylinder(oak, 0.065, leg_h, (sx * (W / 2 - 0.6), sy * (D / 2 - 0.4), leg_h / 2), radius_top=0.1)
    kit.cylinder(vase, 0.11, 0.2, (W / 4, 0, H + 0.1), radius_top=0.07)


def minimalist_lamp(kit: Kit):
    """Halo Lamp: cantilevered arm holding a floating halo ring (Rare)."""
    base = kit.slot("base", "highlight", "SmoothPlastic")
    oak = kit.slot("oak", "contrast", "Wood")
    metal = kit.slot("metal", "highlight", "Metal")
    halo = kit.slot("halo", "body", "SmoothPlastic")
    diffuser = kit.slot("diffuser", "secondary", "SmoothPlastic")
    pole_x = -0.38
    kit.box(base, (0.9, 0.9, 0.1), (-0.18, 0, 0.05), bevel=0.03)
    kit.cylinder(oak, 0.21, 0.22, (-0.18, 0, 0.21), bevel=0.04)
    kit.cylinder(metal, 0.04, 4.25, (pole_x, 0, 0.1 + 2.125), bevel=0.0, vertices=16)
    arm_z = 4.35
    kit.tube(metal, [(pole_x, 0, arm_z - 0.2), (pole_x, 0, arm_z), (0.28, 0, arm_z)], 0.035)
    kit.cylinder(metal, 0.025, 0.3, (0.28, 0, arm_z - 0.15), bevel=0.0, vertices=12)
    halo_z = arm_z - 0.35
    kit.torus(halo, 0.4, 0.04, (0.28, 0, halo_z))
    kit.cylinder(diffuser, 0.36, 0.04, (0.28, 0, halo_z), bevel=0.01, vertices=48)


def minimalist_decor(kit: Kit):
    """Balance Stones: five smooth stones stacked off-center on oak (Epic)."""
    oak = kit.slot("oak", "contrast", "Wood")
    charcoal = kit.slot("charcoal", "highlight", "SmoothPlastic")
    greige = kit.slot("greige", "secondary", "SmoothPlastic")
    white = kit.slot("white", "body", "SmoothPlastic")
    glint = kit.slot("glint", "body", "Neon")
    kit.box(oak, (1.6, 1.3, 0.12), (0, 0, 0.06), bevel=0.03)
    stones = (
        ((1.35, 1.1, 0.55), 0.0, 0.0, charcoal),
        ((1.1, 0.92, 0.48), 0.08, 0.04, greige),
        ((0.88, 0.76, 0.42), -0.05, -0.03, white),
        ((0.68, 0.6, 0.36), 0.06, 0.02, greige),
        ((0.48, 0.44, 0.32), -0.03, 0.0, charcoal),
    )
    z = 0.12
    for i, (size, x, y, slot_name) in enumerate(stones):
        if i:
            z -= 0.06
        kit.sphere(slot_name, 0.5, (x, y, z + size[2] / 2), scale=size, segments=32)
        z += size[2]
    kit.cylinder(glint, 0.3, 0.015, (0.02, 0.0, 1.42), bevel=0.0, vertices=32)


MODELS = {
    "minimalist_sofa": minimalist_sofa,
    "minimalist_bed": minimalist_bed,
    "minimalist_table": minimalist_table,
    "minimalist_lamp": minimalist_lamp,
    "minimalist_decor": minimalist_decor,
}
