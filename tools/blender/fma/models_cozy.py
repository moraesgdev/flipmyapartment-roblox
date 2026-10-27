"""Cozy: rounded soft volumes, fabrics, warm palette, layered textiles.
Palette: body = terracotta, secondary = peach, highlight = cream, contrast = sage.
Axes: X = width, -Y = front, Z = up; origin at the floor-contact center."""

from __future__ import annotations

import math

from .lib import Kit

rad = math.radians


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


def cozy_bed(kit: Kit):
    """Snuggle Bed: upholstered frame, puffy duvet, pillow pile and a blanket over the foot (Uncommon)."""
    W, D = kit.W, kit.D
    frame = kit.slot("frame", "body", "Fabric")
    duvet = kit.slot("duvet", "secondary", "Fabric")
    cream = kit.slot("cream", "highlight", "Fabric")
    sage = kit.slot("sage", "contrast", "Fabric")
    seam = kit.slot("seam", "secondary", "Fabric", shade=-0.15)
    kit.cushion(frame, (W - 0.4, D, 0.55), (0.2, 0, 0.275), puff=0.3)
    kit.cushion(frame, (0.5, D, 1.65), (-W / 2 + 0.25, 0, 0.825), puff=0.4)
    kit.box(seam, (0.04, D - 0.2, 0.05), (-W / 2 + 0.5, 0, 1.1), bevel=0.01)
    kit.cushion(cream, (W - 0.7, D - 0.4, 0.4), (0.3, 0, 0.7), puff=0.2)
    kit.cushion(duvet, (W - 1.7, D - 0.1, 0.5), (0.65, 0, 0.98), puff=0.5)
    pile = (
        ((0.75, 1.6, 0.55), (-W / 2 + 0.85, -0.85, 1.12), cream),
        ((0.75, 1.6, 0.55), (-W / 2 + 0.85, 0.85, 1.12), cream),
        ((0.6, 1.1, 0.45), (-W / 2 + 1.2, -0.4, 1.3), duvet),
        ((0.55, 1.0, 0.45), (-W / 2 + 1.25, 0.55, 1.3), sage),
        ((0.4, 0.6, 0.4), (-W / 2 + 1.55, 0.05, 1.45), frame),
    )
    for size, center, slot_name in pile:
        kit.cushion(slot_name, size, center, puff=0.5, rotation=(0, rad(-12), 0))
    kit.drape_over(sage, W / 2 - 0.42, 0, 1.2, radius=0.4, width=D - 0.3, hang_inner=0.15, hang_outer=0.7,
                   thickness=0.07)


def cozy_table(kit: Kit):
    """Hearth Table: rounded plank top on two drum legs, with a trio of candles."""
    W, D = kit.W, kit.D
    top = kit.slot("top", "body", "WoodPlanks")
    drum = kit.slot("drum", "secondary", "Wood")
    foot = kit.slot("foot", "body", "Wood", shade=-0.3)
    wax = kit.slot("wax", "highlight", "SmoothPlastic")
    wax2 = kit.slot("wax_sage", "contrast", "SmoothPlastic")
    flame = kit.slot("flame", "#FFC86B", "SmoothPlastic")
    top_z, top_h = 1.75, 0.2
    kit.box(top, (W - D, D, top_h), (0, 0, top_z), bevel=0.05)
    for side in (-1, 1):
        kit.cylinder(top, D / 2, top_h, (side * (W / 2 - D / 2), 0, top_z), bevel=0.05, vertices=48)
        x = side * (W / 2 - 1.1)
        height = top_z - top_h / 2 - 0.15
        kit.cylinder(drum, 0.42, height, (x, 0, 0.15 + height / 2), bevel=0.04)
        for z in (0.45, 0.15 + height - 0.3):
            kit.torus(foot, 0.43, 0.035, (x, 0, z))
        kit.cylinder(foot, 0.52, 0.15, (x, 0, 0.075), bevel=0.04)
    for i, (x, height) in enumerate(((-0.35, 0.38), (0.0, 0.26), (0.32, 0.32))):
        y = -0.15 + i * 0.08
        kit.cylinder(wax2 if i == 1 else wax, 0.1, height, (x, y, top_z + top_h / 2 + height / 2), bevel=0.02)
        kit.sphere(flame, 0.04, (x, y, top_z + top_h / 2 + height + 0.05), scale=(1, 1, 1.8), segments=12)


def cozy_lamp(kit: Kit):
    """Linen Lamp: wooden tripod under a warm fabric drum shade (Uncommon)."""
    wood = kit.slot("wood", "body", "Wood", shade=-0.3)
    shade = kit.slot("shade", "secondary", "Fabric")
    trim = kit.slot("trim", "body", "Fabric")
    bulb = kit.slot("bulb", "highlight", "SmoothPlastic")
    apex = (0, 0, 3.3)
    for i in range(3):
        angle = rad(120 * i + 90)
        foot = (math.cos(angle) * 0.55, math.sin(angle) * 0.55, 0.06)
        kit.tube(wood, [foot, apex], 0.055)
        kit.cylinder(wood, 0.09, 0.06, (foot[0], foot[1], 0.03))
    kit.sphere(wood, 0.1, apex)
    kit.cylinder(wood, 0.04, 0.4, (0, 0, 3.5), bevel=0.0, vertices=16)
    shade_z, shade_h = 4.25, 1.1
    kit.cylinder(shade, 0.62, shade_h, (0, 0, shade_z), bevel=0.02, vertices=48)
    for sign in (-1, 1):
        kit.torus(trim, 0.63, 0.035, (0, 0, shade_z + sign * (shade_h / 2 - 0.03)))
    kit.sphere(bulb, 0.17, (0, 0, shade_z - 0.25))


def cozy_decor(kit: Kit):
    """Reading Nook Stack: stacked books, a folded knit blanket and a mug."""
    terracotta = kit.slot("book_a", "body", "SmoothPlastic")
    sage = kit.slot("book_b", "contrast", "SmoothPlastic")
    peach = kit.slot("book_c", "secondary", "SmoothPlastic")
    pages = kit.slot("pages", "highlight", "SmoothPlastic")
    knit = kit.slot("knit", "contrast", "Fabric")
    mug = kit.slot("mug", "highlight", "SmoothPlastic")
    books = (
        ((1.6, 1.2, 0.3), 4, terracotta),
        ((1.45, 1.1, 0.28), -6, sage),
        ((1.55, 1.05, 0.26), 9, peach),
        ((1.3, 0.95, 0.3), -3, terracotta),
    )
    z = 0.0
    for size, turn, slot_name in books:
        rotation = (0, 0, rad(turn))
        kit.box(slot_name, size, (0, 0, z + size[2] / 2), bevel=0.03, rotation=rotation)
        kit.box(pages, (size[0] - 0.1, size[1] + 0.01, size[2] - 0.08), (0.04, 0, z + size[2] / 2), bevel=0.01,
                rotation=rotation)
        z += size[2]
    for layer in range(3):
        kit.cushion(knit, (1.15, 0.9, 0.11), (-0.05, 0, z + 0.055 + layer * 0.1), puff=0.45)
    kit.cylinder(knit, 0.15, 0.9, (0.52, 0, z + 0.15), axis="Y", bevel=0.03)
    z += 0.3
    kit.cylinder(mug, 0.15, 0.36, (-0.2, 0.1, z + 0.18), bevel=0.03)
    kit.torus(mug, 0.09, 0.025, (-0.02, 0.1, z + 0.2), rotation=(rad(90), 0, 0))


MODELS = {
    "cozy_sofa": cozy_sofa,
    "cozy_bed": cozy_bed,
    "cozy_table": cozy_table,
    "cozy_lamp": cozy_lamp,
    "cozy_decor": cozy_decor,
}
