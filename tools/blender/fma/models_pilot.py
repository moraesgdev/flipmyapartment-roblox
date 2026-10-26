"""Pilot furniture (one strong item per style family) for the Blender pipeline.

Axes: X = width, -Y = front, Z = up; origin at the floor-contact center.
Dimensions come from the Kit (GameConfig nominal sizes in studs).
"""

from __future__ import annotations

import math

from .lib import Kit


def gamer_sofa(kit: Kit):
    """Pixel Sofa: chamfered pixel blocks, stitched seats, three RGB strips."""
    W, D = kit.W, kit.D
    body = kit.slot("body", "body", "Fabric")
    frame = kit.slot("frame", "secondary", "Fabric")
    accent = kit.slot("accent", "highlight", "SmoothPlastic")
    feet = kit.slot("feet", "contrast", "SmoothPlastic")
    rgb = [kit.slot(f"rgb{i}", "highlight", "Neon", rgb_phase=i / 3) for i in range(3)]

    foot_h = 0.15
    for x in (-W / 2 + 0.5, W / 2 - 0.5):
        for y in (-D / 2 + 0.35, D / 2 - 0.35):
            kit.box(feet, (0.3, 0.3, foot_h), (x, y, foot_h / 2), bevel=0.03)
    base_top = foot_h + 0.6
    kit.box(body, (W - 1.2, D, 0.6), (0, 0, foot_h + 0.3), bevel=0.07)
    kit.box(rgb[0], (W - 1.3, 0.05, 0.07), (0, -D / 2 - 0.02, foot_h + 0.1), bevel=0.02)

    for i, side in enumerate((-1, 1)):
        x = side * (W / 2 - 0.3)
        kit.box(frame, (0.6, D, 1.0), (x, 0, foot_h + 0.5), bevel=0.07)
        kit.box(frame, (0.6, D - 0.6, 0.42), (x, 0.3, foot_h + 1.2), bevel=0.07)
        kit.box(accent, (0.6, 0.6, 0.32), (x, -D / 2 + 0.3, foot_h + 1.15), bevel=0.06)
        kit.box(rgb[i + 1], (0.64, D + 0.03, 0.06), (x, 0, foot_h + 1.0), bevel=0.02)

    seat_w = (W - 1.2) / 2
    for i in range(2):
        x = -W / 2 + 0.6 + seat_w * (i + 0.5)
        kit.cushion(body, (seat_w - 0.08, D - 0.55, 0.42), (x, -0.27, base_top + 0.21), puff=0.22)
    kit.box(accent, (0.05, D - 0.6, 0.06), (0, -0.27, base_top + 0.44), bevel=0.015)

    back_w = (W - 1.2) / 3
    for i, height in enumerate((1.15, 1.45, 1.15)):
        x = -W / 2 + 0.6 + back_w * (i + 0.5)
        kit.box(frame, (back_w - 0.1, 0.5, height), (x, D / 2 - 0.25, base_top + height / 2), bevel=0.09)
        # Pixel grid seam across each back block.
        kit.box(accent, (back_w - 0.12, 0.04, 0.04), (x, D / 2 - 0.52, base_top + height * 0.55), bevel=0.01)


def luxury_bed(kit: Kit):
    """Imperial Bed: deep diamond-tufted headboard, gold rails and crystal posts."""
    W, D = kit.W, kit.D
    fabric = kit.slot("fabric", "body", "Fabric")
    cream = kit.slot("cream", "secondary", "Fabric")
    gold = kit.slot("gold", "highlight", "Metal")
    slate = kit.slot("slate", "contrast", "Fabric")
    tufting = kit.slot("tufting", "secondary", "Fabric")
    crystal = kit.slot("crystal", "#CDEBFF", "Glass", transparency=0.2)
    glow = kit.slot("glow", "highlight", "Neon")
    orb = kit.slot("orb", "highlight", "Metal")  # Legendary idle part: its own MeshPart.

    kit.box(fabric, (W - 0.35, D, 0.5), (0.175, 0, 0.25), bevel=0.09)
    kit.box(gold, (W - 0.33, D + 0.04, 0.05), (0.175, 0, 0.47), bevel=0.015)
    for y in (-D / 2 - 0.02, D / 2 + 0.02):
        kit.box(glow, (W - 0.5, 0.04, 0.05), (0.2, y, 0.03), bevel=0.01)
    kit.box(glow, (0.04, D - 0.3, 0.05), (W / 2 + 0.02, 0, 0.03), bevel=0.01)

    kit.cushion(cream, (W - 0.6, D - 0.2, 0.46), (0.3, 0, 0.5 + 0.23), puff=0.2)
    kit.cushion(slate, (3.4, D - 0.06, 0.16), (W / 2 - 1.85, 0, 0.99), puff=0.45)
    kit.cushion(cream, (0.4, D - 0.04, 0.22), (W / 2 - 3.5, 0, 1.02), puff=0.45)

    head_x = -W / 2 + 0.175
    head_top = 2.0
    kit.box(fabric, (0.4, D, head_top - 0.2), (head_x, 0, (head_top - 0.2) / 2), bevel=0.1)
    # Rolled top edge gives the headboard a soft, arched upholstered crown.
    kit.cylinder(fabric, 0.2, D, (head_x, 0, head_top - 0.2), axis="Y", bevel=0.05)
    kit.tufted_panel(
        tufting,
        (D - 0.6, 0.26, 1.35),
        (head_x + 0.27, 0, 1.15),
        rows=3,
        cols=5,
        depth=0.17,
        button_slot=gold,
        button_radius=0.06,
        turn_z=math.pi / 2,
    )
    kit.cylinder(gold, 0.09, D + 0.1, (head_x, 0, head_top + 0.06), axis="Y")
    for y in (-D / 2 - 0.04, D / 2 + 0.04):
        kit.sphere(gold, 0.13, (head_x, y, head_top + 0.12))

    for y in (-D / 2 + 0.15, D / 2 - 0.15):
        kit.cylinder(gold, 0.09, 1.9, (W / 2 - 0.15, y, 0.95), axis="Z", bevel=0.01)
        kit.cylinder(gold, 0.13, 0.08, (W / 2 - 0.15, y, 0.04), axis="Z")
        kit.gem(crystal, 0.15, (W / 2 - 0.15, y, 2.02))

    for i, y in enumerate((-D / 4, D / 4)):
        kit.cushion(cream, (0.75, D / 2 - 0.4, 0.42), (-W / 2 + 0.85, y, 1.17), puff=0.45,
                    rotation=(0, math.radians(-14), 0))
        kit.cushion(gold if i == 0 else slate, (0.34, D / 2 - 1.0, 0.3), (-W / 2 + 1.3, y * 0.85, 1.12),
                    puff=0.5, rotation=(0, math.radians(-10), 0))

    kit.sphere(orb, 0.11, (head_x, 0, head_top + 0.3))


def cozy_sofa(kit: Kit):
    """Cloud Sofa: plump subdivided puffs, rolled arms, draped knit throw."""
    W, D = kit.W, kit.D
    upholstery = kit.slot("upholstery", "body", "Fabric")
    puff = kit.slot("puff", "secondary", "Fabric")
    cream = kit.slot("pillow", "highlight", "Fabric")
    throw = kit.slot("throw", "contrast", "Fabric")
    wood = kit.slot("feet", "body", "Wood", shade=-0.35)

    for x in (-W / 2 + 0.6, W / 2 - 0.6):
        for y in (-D / 2 + 0.4, D / 2 - 0.4):
            kit.cylinder(wood, 0.11, 0.22, (x, y, 0.11), radius_top=0.08)

    kit.cushion(upholstery, (W - 0.9, D - 0.3, 0.6), (0, 0, 0.2 + 0.3), puff=0.3)
    for side in (-1, 1):
        kit.cushion(upholstery, (1.0, D, 1.4), (side * (W / 2 - 0.5), 0, 0.2 + 0.7), puff=0.48)

    back_w = (W - 1.4) / 3
    for i in range(3):
        x = -W / 2 + 0.7 + back_w * (i + 0.5)
        kit.cushion(upholstery, (back_w + 0.25, 0.9, 1.3), (x, D / 2 - 0.45, 0.75 + 0.62), puff=0.48,
                    rotation=(math.radians(-8), 0, 0))
        kit.cushion(puff, (back_w + 0.15, D - 0.7, 0.58), (x, -0.25, 0.75 + 0.22), puff=0.48)

    kit.cushion(cream, (0.85, 0.32, 0.8), (-W / 2 + 1.4, D / 2 - 1.05, 1.42), puff=0.5,
                rotation=(math.radians(-15), math.radians(8), math.radians(-10)))
    kit.cushion(throw, (0.75, 0.3, 0.7), (W / 2 - 1.4, D / 2 - 1.05, 1.38), puff=0.5,
                rotation=(math.radians(-15), math.radians(-8), math.radians(10)))

    # Knit throw bent over the right arm like real cloth.
    kit.drape_over(throw, W / 2 - 0.5, 0.15, 1.63, radius=0.53, width=D * 0.55,
                   hang_inner=0.3, hang_outer=0.85)


MODELS = {
    "gamer_sofa": gamer_sofa,
    "luxury_bed": luxury_bed,
    "cozy_sofa": cozy_sofa,
}
