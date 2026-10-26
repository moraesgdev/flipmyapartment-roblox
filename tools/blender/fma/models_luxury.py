"""Luxury: tufting, reflective gold, crystal and warm glow.
Palette: body = deep navy, secondary = cream, highlight = gold, contrast = slate.
Axes: X = width, -Y = front, Z = up; origin at the floor-contact center."""

from __future__ import annotations

import math

from .lib import Kit

rad = math.radians


def luxury_sofa(kit: Kit):
    """Chesterfield Sofa: deep-tufted back, rolled arms, gold feet and piping (Epic)."""
    W, D = kit.W, kit.D
    velvet = kit.slot("velvet", "body", "Fabric")
    gold = kit.slot("gold", "highlight", "Metal")
    glow = kit.slot("glow", "highlight", "Neon")
    foot_h = 0.3
    for x in (-W / 2 + 0.45, W / 2 - 0.45):
        for y in (-D / 2 + 0.35, D / 2 - 0.35):
            kit.cylinder(gold, 0.08, foot_h - 0.08, (x, y, (foot_h - 0.08) / 2), radius_top=0.06)
            kit.sphere(gold, 0.1, (x, y, foot_h - 0.06), segments=16)
    base_h = 0.6
    kit.box(velvet, (W - 0.5, D, base_h), (0, 0, foot_h + base_h / 2), bevel=0.08)
    kit.box(gold, (W - 0.5, 0.04, 0.06), (0, -D / 2 - 0.02, foot_h + 0.05), bevel=0.01)
    kit.box(glow, (W - 0.7, 0.02, 0.03), (0, -D / 2 - 0.01, foot_h + base_h - 0.02), bevel=0.005)
    seat_z = foot_h + base_h
    back_h = 1.15
    kit.tufted_panel(velvet, (W - 0.5, 0.5, back_h), (0, D / 2 - 0.25, seat_z + back_h / 2),
                     rows=2, cols=6, depth=0.12, button_slot=gold, button_radius=0.05)
    kit.cylinder(velvet, 0.28, W - 0.5, (0, D / 2 - 0.28, seat_z + back_h), axis="X", bevel=0.05)
    kit.box(glow, (W - 0.7, 0.02, 0.03), (0, D / 2 - 0.57, seat_z + back_h - 0.1), bevel=0.005)
    for side in (-1, 1):
        x = side * (W / 2 - 0.4)
        kit.box(velvet, (0.65, D, 0.95), (x, 0, seat_z + 0.275), bevel=0.08)
        kit.cylinder(velvet, 0.4, D, (x, 0, seat_z + 0.65), axis="Y", bevel=0.06)
        kit.cylinder(gold, 0.25, 0.04, (x, -D / 2 - 0.02, seat_z + 0.65), axis="Y")
    seat_w = (W - 2.1) / 3
    for i in range(3):
        x = -W / 2 + 1.05 + seat_w * (i + 0.5)
        kit.cushion(velvet, (seat_w - 0.05, D - 0.55, 0.36), (x, -0.2, seat_z + 0.18), puff=0.25)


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


def luxury_table(kit: Kit):
    """Marble Gala Table: pale stone slab, gold edge, turned gold trestles, crystal centerpiece (Rare)."""
    W, D, H = kit.W, kit.D, kit.H
    stone = kit.slot("stone", "secondary", "SmoothPlastic")
    gold = kit.slot("gold", "highlight", "Metal")
    slate = kit.slot("slate", "contrast", "Metal")
    crystal = kit.slot("crystal", "#CDEBFF", "Glass", transparency=0.15)
    top_h = 0.18
    kit.box(stone, (W - 0.08, D - 0.08, top_h), (0, 0, H - top_h / 2), bevel=0.04)
    for y in (-D / 2 + 0.02, D / 2 - 0.02):
        kit.box(gold, (W, 0.04, 0.06), (0, y, H - top_h / 2), bevel=0.01)
    for x in (-W / 2 + 0.02, W / 2 - 0.02):
        kit.box(gold, (0.04, D, 0.06), (x, 0, H - top_h / 2), bevel=0.01)
    column_h = H - top_h - 0.14
    for side in (-1, 1):
        x = side * (W / 2 - 0.9)
        kit.box(slate, (0.8, D - 0.6, 0.14), (x, 0, 0.07), bevel=0.04)
        kit.cylinder(gold, 0.3, column_h * 0.3, (x, 0, 0.14 + column_h * 0.15), radius_top=0.15)
        kit.cylinder(gold, 0.13, column_h * 0.4, (x, 0, 0.14 + column_h * 0.5), bevel=0.01)
        kit.cylinder(gold, 0.15, column_h * 0.3, (x, 0, 0.14 + column_h * 0.85), radius_top=0.27)
        kit.torus(gold, 0.15, 0.03, (x, 0, 0.14 + column_h * 0.3))
        kit.torus(gold, 0.15, 0.03, (x, 0, 0.14 + column_h * 0.7))
    kit.cylinder(slate, 0.07, W - 1.8, (0, 0, 0.14 + column_h * 0.5), axis="X", bevel=0.01)
    kit.cylinder(gold, 0.15, 0.04, (0, 0, H + 0.02))
    kit.gem(crystal, 0.09, (0, 0, H + 0.11))


def luxury_lamp(kit: Kit):
    """Crystal Lamp: gold-and-slate stem under a faceted crystal shade with drops (Epic)."""
    gold = kit.slot("gold", "highlight", "Metal")
    slate = kit.slot("slate", "contrast", "Metal")
    base = kit.slot("base", "body", "SmoothPlastic")
    crystal = kit.slot("crystal", "secondary", "Glass", transparency=0.35)
    bulb = kit.slot("bulb", "secondary", "Neon")
    kit.cylinder(gold, 0.5, 0.14, (0, 0, 0.07), bevel=0.03)
    kit.cylinder(base, 0.35, 0.12, (0, 0, 0.2), bevel=0.03)
    kit.cylinder(slate, 0.06, 2.4, (0, 0, 0.26 + 1.2), bevel=0.0, vertices=16)
    kit.sphere(gold, 0.13, (0, 0, 1.5))
    kit.cylinder(gold, 0.15, 0.12, (0, 0, 2.7), bevel=0.02)
    shade_z, shade_h = 3.45, 1.3
    kit.cylinder(crystal, 0.62, shade_h, (0, 0, shade_z), vertices=8, bevel=0.0)
    kit.cylinder(crystal, 0.62, 0.35, (0, 0, shade_z + shade_h / 2 + 0.175), vertices=8, radius_top=0.12, bevel=0.0)
    kit.cylinder(crystal, 0.12, 0.3, (0, 0, shade_z - shade_h / 2 - 0.15), vertices=8, radius_top=0.62, bevel=0.0)
    kit.sphere(bulb, 0.19, (0, 0, shade_z))
    for sign in (-1, 1):
        kit.torus(gold, 0.63, 0.025, (0, 0, shade_z + sign * (shade_h / 2 - 0.02)))
    for i in range(8):
        angle = rad(45 * i)
        kit.gem(crystal, 0.07, (math.cos(angle) * 0.5, math.sin(angle) * 0.5, shade_z - shade_h / 2 - 0.12))
    kit.cylinder(gold, 0.05, 0.18, (0, 0, shade_z + shade_h / 2 + 0.44), bevel=0.0)


def luxury_decor(kit: Kit):
    """Gilded Crown: navy column, spiked gold crown with jewels, floating centerpiece (Legendary)."""
    slate = kit.slot("plinth", "contrast", "SmoothPlastic")
    navy = kit.slot("column", "body", "SmoothPlastic")
    gold = kit.slot("gold", "highlight", "Metal")
    jewel = kit.slot("jewel", "secondary", "Glass", transparency=0.1)
    glow = kit.slot("glow", "highlight", "Neon")
    gem = kit.slot("gem", "highlight", "Neon")  # Legendary idle part.
    kit.box(slate, (1.5, 1.5, 0.14), (0, 0, 0.07), bevel=0.04)
    column_h = 1.15
    kit.cylinder(navy, 0.475, column_h, (0, 0, 0.14 + column_h / 2), bevel=0.03, vertices=48)
    for z in (0.25, 0.14 + column_h - 0.08):
        kit.torus(gold, 0.49, 0.04, (0, 0, z))
    ring_z = 0.14 + column_h + 0.1
    kit.torus(gold, 0.55, 0.07, (0, 0, ring_z))
    for i in range(6):
        angle = rad(60 * i)
        x, y = math.cos(angle) * 0.55, math.sin(angle) * 0.55
        kit.cylinder(gold, 0.09, 0.42, (x, y, ring_z + 0.25), radius_top=0.0, vertices=4, bevel=0.0)
        kit.gem(jewel, 0.075, (x, y, ring_z + 0.52))
    kit.cylinder(glow, 0.45, 0.03, (0, 0, ring_z + 0.02), bevel=0.0, vertices=32)
    kit.gem(gem, 0.24, (0, 0, ring_z + 0.72))


MODELS = {
    "luxury_sofa": luxury_sofa,
    "luxury_bed": luxury_bed,
    "luxury_table": luxury_table,
    "luxury_lamp": luxury_lamp,
    "luxury_decor": luxury_decor,
}
