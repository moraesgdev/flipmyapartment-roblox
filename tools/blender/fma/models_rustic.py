"""Rustic: visible wood, thick joins, small constructive details, linen.
Palette: body = dark wood, secondary = mid wood, highlight = linen, contrast = sage.
Axes: X = width, -Y = front, Z = up; origin at the floor-contact center."""

from __future__ import annotations

import math

from .lib import Kit

rad = math.radians


def _brace(kit: Kit, slot: str, x: float, y0: float, z0: float, y1: float, z1: float, thickness=(0.16, 0.14)):
    """Straight timber brace in the YZ plane between two points."""
    length = math.hypot(y1 - y0, z1 - z0)
    angle = math.atan2(z1 - z0, y1 - y0)
    kit.box(slot, (thickness[0], length, thickness[1]), (x, (y0 + y1) / 2, (z0 + z1) / 2), bevel=0.025,
            rotation=(angle, 0, 0))


def rustic_sofa(kit: Kit):
    """Timber Sofa: exposed post-and-rail frame, slatted deck, deep linen cushions (Uncommon)."""
    W, D = kit.W, kit.D
    frame = kit.slot("frame", "body", "Wood")
    rail = kit.slot("rail", "secondary", "Wood")
    deck = kit.slot("deck", "secondary", "WoodPlanks")
    linen = kit.slot("linen", "highlight", "Fabric")
    pillow = kit.slot("pillow", "contrast", "Fabric")
    peg = kit.slot("peg", "highlight", "Wood", shade=-0.2)
    post = 0.34
    front_h, back_h = 1.35, 2.3
    for side in (-1, 1):
        x = side * (W / 2 - post / 2)
        kit.box(frame, (post, post, front_h), (x, -D / 2 + post / 2, front_h / 2), bevel=0.04)
        kit.box(frame, (post, post, back_h), (x, D / 2 - post / 2, back_h / 2), bevel=0.04)
        kit.box(rail, (post + 0.06, D, 0.2), (x, 0, front_h + 0.1), bevel=0.04)
        kit.box(frame, (0.2, D - 2 * post, 0.2), (x, 0, 0.45), bevel=0.03)
        for y in (-D / 2 - 0.01, D / 2 + 0.01):
            kit.cylinder(peg, 0.055, 0.06, (x, y, front_h - 0.15 if y < 0 else back_h - 0.35), axis="Y")
    kit.box(rail, (W - 2 * post, 0.3, 0.28), (0, D / 2 - 0.17, back_h - 0.2), bevel=0.04)
    kit.box(frame, (W - 2 * post, 0.3, 0.28), (0, -D / 2 + 0.17, 0.45), bevel=0.04)
    slat_count = 7
    slat_w = (W - 2 * post) / slat_count
    for i in range(slat_count):
        kit.box(deck, (slat_w - 0.04, D - 0.3, 0.12), (-W / 2 + post + slat_w * (i + 0.5), 0, 0.67), bevel=0.02)
    seat_w = (W - 2 * post) / 2
    for i in range(2):
        x = -W / 2 + post + seat_w * (i + 0.5)
        kit.cushion(linen, (seat_w - 0.06, D - 0.55, 0.55), (x, -0.12, 0.75 + 0.275), puff=0.32)
        kit.cushion(linen, (seat_w - 0.12, 0.42, 1.0), (x, D / 2 - 0.55, 1.3 + 0.5), puff=0.3,
                    rotation=(rad(-10), 0, 0))
        kit.cushion(pillow, (0.7, 0.24, 0.6), (x + (-0.6 if i == 0 else 0.6), D / 2 - 0.88, 1.55), puff=0.5,
                    rotation=(rad(-15), 0, rad(8 if i == 0 else -8)))


def rustic_bed(kit: Kit):
    """Farmhouse Bed: tall plank headboard, low plank footboard, quilt with a strip."""
    W, D = kit.W, kit.D
    dark = kit.slot("planks_dark", "body", "WoodPlanks")
    light = kit.slot("planks_light", "secondary", "WoodPlanks")
    rail = kit.slot("rail", "body", "Wood")
    mattress = kit.slot("mattress", "highlight", "Fabric")
    quilt = kit.slot("quilt", "contrast", "Fabric")
    strip = kit.slot("strip", "secondary", "Fabric")
    plank_d = D / 5
    for i, height in enumerate((1.85, 2.05, 2.2, 2.05, 1.85)):
        y = -D / 2 + plank_d * (i + 0.5)
        kit.box(light if i % 2 else dark, (0.26, plank_d - 0.04, height), (-W / 2 + 0.13, y, height / 2), bevel=0.03)
    for i in range(3):
        y = -D / 2 + D / 3 * (i + 0.5)
        kit.box(light if i == 1 else dark, (0.24, D / 3 - 0.04, 1.05), (W / 2 - 0.12, y, 0.525), bevel=0.03)
    kit.box(rail, (0.36, D + 0.1, 0.12), (-W / 2 + 0.13, 0, 2.26), bevel=0.03)
    kit.box(rail, (0.34, D + 0.06, 0.1), (W / 2 - 0.12, 0, 1.1), bevel=0.03)
    for y in (-D / 2 + 0.13, D / 2 - 0.13):
        kit.box(rail, (W - 0.5, 0.26, 0.38), (0, y, 0.45), bevel=0.04)
    kit.cushion(mattress, (W - 0.55, D - 0.3, 0.42), (0, 0, 0.85), puff=0.2)
    kit.cushion(quilt, (2.7, D - 0.12, 0.12), (W / 2 - 1.75, 0, 1.08), puff=0.45)
    kit.cushion(strip, (0.32, D - 0.1, 0.13), (W / 2 - 2.25, 0, 1.085), puff=0.45)
    for y in (-D / 4, D / 4):
        kit.cushion(mattress, (0.72, D / 2 - 0.4, 0.32), (-W / 2 + 0.78, y, 1.22), puff=0.45,
                    rotation=(0, rad(-12), 0))


def rustic_table(kit: Kit):
    """Trestle Table: thick plank top with breadboard ends and diagonal cross braces (Uncommon)."""
    W, D, H = kit.W, kit.D, kit.H
    top = kit.slot("top", "secondary", "WoodPlanks")
    frame = kit.slot("frame", "body", "Wood")
    top_h = 0.25
    kit.box(top, (W - 0.5, D, top_h), (0, 0, H - top_h / 2), bevel=0.03)
    for side in (-1, 1):
        kit.box(frame, (0.25, D, top_h + 0.02), (side * (W / 2 - 0.125), 0, H - top_h / 2), bevel=0.04)
    leg_x, leg_y = W / 2 - 0.45, D / 2 - 0.3
    for sx in (-1, 1):
        for sy in (-1, 1):
            kit.box(frame, (0.3, 0.3, H - top_h), (sx * leg_x, sy * leg_y, (H - top_h) / 2), bevel=0.04)
        _brace(kit, frame, sx * leg_x, -(leg_y - 0.15), 0.3, leg_y - 0.15, H - top_h - 0.25)
        _brace(kit, frame, sx * leg_x, leg_y - 0.15, 0.3, -(leg_y - 0.15), H - top_h - 0.25)
    kit.box(frame, (2 * leg_x - 0.3, 0.2, 0.2), (0, 0, 0.75), bevel=0.03)


def rustic_lamp(kit: Kit):
    """Lantern Lamp: cross-foot post carrying a caged wooden lantern with a linen diffuser."""
    wood = kit.slot("wood", "body", "Wood")
    post = kit.slot("post", "secondary", "Wood")
    roof = kit.slot("roof", "secondary", "WoodPlanks")
    iron = kit.slot("iron", "contrast", "Metal")
    diffuser = kit.slot("diffuser", "highlight", "SmoothPlastic")
    kit.box(wood, (1.2, 0.24, 0.2), (0, 0, 0.1), bevel=0.04)
    kit.box(wood, (0.24, 1.2, 0.2), (0, 0, 0.1), bevel=0.04)
    kit.box(post, (0.24, 0.24, 3.0), (0, 0, 1.7), bevel=0.04)
    bottom, top = 3.2, 4.4
    kit.box(wood, (0.95, 0.95, 0.14), (0, 0, bottom + 0.07), bevel=0.03)
    kit.box(wood, (1.0, 1.0, 0.14), (0, 0, top + 0.07), bevel=0.03)
    mid = (bottom + top) / 2 + 0.07
    for x in (-0.4, 0.4):
        for y in (-0.4, 0.4):
            kit.box(wood, (0.13, 0.13, top - bottom - 0.14), (x, y, mid), bevel=0.02)
    for z in (bottom + 0.5, bottom + 0.85):
        for y in (-0.42, 0.42):
            kit.cylinder(iron, 0.025, 0.8, (0, y, z), axis="X", bevel=0.0, vertices=12)
        for x in (-0.42, 0.42):
            kit.cylinder(iron, 0.025, 0.8, (x, 0, z), axis="Y", bevel=0.0, vertices=12)
    kit.box(diffuser, (0.56, 0.56, 0.95), (0, 0, mid), bevel=0.06)
    for side in (-1, 1):
        kit.box(roof, (1.08, 0.62, 0.08), (0, side * 0.26, top + 0.31), bevel=0.02,
                rotation=(rad(side * 32), 0, 0))
    kit.torus(iron, 0.11, 0.025, (0, 0, top + 0.62), rotation=(rad(90), 0, 0))


def rustic_decor(kit: Kit):
    """Carved Totem: stacked timber blocks, a stone band and a carved owl head (Rare)."""
    dark = kit.slot("dark", "body", "Wood")
    mid = kit.slot("mid", "secondary", "Wood")
    stone = kit.slot("stone", "contrast", "SmoothPlastic")
    eye = kit.slot("eye", "highlight", "SmoothPlastic")
    kit.cylinder(dark, 0.75, 0.35, (0, 0, 0.175), vertices=10, bevel=0.04)
    kit.cylinder(mid, 0.7, 0.06, (0, 0, 0.37), vertices=10, bevel=0.0)
    z = 0.4
    for i, (size, height, angle) in enumerate(((1.0, 0.42, 0), (0.82, 0.38, 45), (0.92, 0.36, 15))):
        kit.box(mid if i % 2 else dark, (size, size, height), (0, 0, z + height / 2), bevel=0.06,
                rotation=(0, 0, rad(angle)))
        z += height
    kit.cylinder(stone, 0.51, 0.16, (0, 0, z + 0.08), vertices=12, bevel=0.03)
    z += 0.16
    kit.box(mid, (0.8, 0.7, 0.55), (0, 0, z + 0.275), bevel=0.1)
    for side in (-1, 1):
        kit.cylinder(eye, 0.09, 0.06, (side * 0.18, -0.36, z + 0.33), axis="Y")
        kit.box(dark, (0.12, 0.5, 0.45), (side * 0.52, 0, z - 0.3), bevel=0.04, rotation=(0, rad(side * -12), 0))
        kit.cylinder(dark, 0.12, 0.3, (side * 0.28, 0, z + 0.68), radius_top=0.0, vertices=4, bevel=0.0)
    kit.box(dark, (0.36, 0.04, 0.06), (0, -0.36, z + 0.13), bevel=0.01)


MODELS = {
    "rustic_sofa": rustic_sofa,
    "rustic_bed": rustic_bed,
    "rustic_table": rustic_table,
    "rustic_lamp": rustic_lamp,
    "rustic_decor": rustic_decor,
}
