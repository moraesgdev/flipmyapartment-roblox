"""Modern: horizontal silhouettes, cool contrast, slim metal accents.
Palette: body = navy, secondary = light grey, highlight = steel, contrast = tan.
Axes: X = width, -Y = front, Z = up; origin at the floor-contact center."""

from __future__ import annotations

import math

from .lib import Kit

rad = math.radians


def modern_sofa(kit: Kit):
    """Linear Sofa: low modular body, split cushions, slim metal feet."""
    W, D = kit.W, kit.D
    body = kit.slot("body", "body", "Fabric")
    cushion = kit.slot("cushion", "secondary", "Fabric")
    metal = kit.slot("metal", "highlight", "Metal")
    foot_h, base_h = 0.35, 0.5
    seat_z = foot_h + base_h
    for x in (-W / 2 + 0.45, W / 2 - 0.45):
        for y in (-D / 2 + 0.35, D / 2 - 0.35):
            kit.cylinder(metal, 0.06, foot_h, (x, y, foot_h / 2), radius_top=0.045)
    kit.box(body, (W, D, base_h), (0, 0, foot_h + base_h / 2), bevel=0.07)
    kit.tube(metal, [(-W / 2 + 0.3, -D / 2 - 0.02, foot_h + 0.12), (W / 2 - 0.3, -D / 2 - 0.02, foot_h + 0.12)], 0.03)
    kit.box(body, (W, 0.42, 1.3), (0, D / 2 - 0.21, seat_z + 0.65), bevel=0.09)
    for side in (-1, 1):
        kit.box(body, (0.38, D - 0.42, 0.45), (side * (W / 2 - 0.19), -0.21, seat_z + 0.225), bevel=0.08)
    seat_w = (W - 0.76) / 3
    for i in range(3):
        x = -W / 2 + 0.38 + seat_w * (i + 0.5)
        kit.cushion(cushion, (seat_w - 0.08, D - 0.5, 0.4), (x, -0.17, seat_z + 0.2), puff=0.2)
        kit.cushion(cushion, (seat_w - 0.14, 0.32, 0.8), (x, D / 2 - 0.6, seat_z + 0.82), puff=0.25,
                    rotation=(rad(-8), 0, 0))


def modern_bed(kit: Kit):
    """Platform Bed: floating frame, slim headboard with steel inset, layered pillows."""
    W, D = kit.W, kit.D
    frame = kit.slot("frame", "body", "SmoothPlastic")
    base = kit.slot("base", "body", "SmoothPlastic", shade=-0.4)
    mattress = kit.slot("mattress", "secondary", "Fabric")
    metal = kit.slot("metal", "highlight", "Metal")
    accent = kit.slot("accent", "contrast", "Fabric")
    throw = kit.slot("throw", "body", "Fabric")
    kit.box(base, (W - 1.2, D - 1.2, 0.35), (0.2, 0, 0.175), bevel=0.04)
    kit.box(frame, (W, D, 0.3), (0, 0, 0.5), bevel=0.05)
    for y in (-D / 2, D / 2):
        kit.box(metal, (W - 0.3, 0.04, 0.05), (0.15, y, 0.59), bevel=0.01)
    kit.cushion(mattress, (W - 0.55, D - 0.3, 0.45), (0.27, 0, 0.65 + 0.225), puff=0.15)
    kit.box(frame, (0.22, D, 1.6), (-W / 2 + 0.11, 0, 0.65 + 0.8), bevel=0.05)
    kit.box(metal, (0.05, D - 0.7, 1.05), (-W / 2 + 0.245, 0, 0.65 + 0.85), bevel=0.015)
    pillow_z = 0.65 + 0.45 + 0.18
    for y in (-D / 4, D / 4):
        kit.cushion(mattress, (0.75, D / 2 - 0.35, 0.36), (-W / 2 + 0.75, y, pillow_z), puff=0.45,
                    rotation=(0, rad(-14), 0))
        kit.cushion(accent, (0.42, 0.9, 0.32), (-W / 2 + 1.25, y * 0.8, pillow_z - 0.02), puff=0.45,
                    rotation=(0, rad(-10), 0))
    kit.cushion(throw, (1.3, D - 0.08, 0.1), (W / 2 - 0.95, 0, 0.65 + 0.47), puff=0.45)


def modern_table(kit: Kit):
    """Glassline Table: angled tubular base under a translucent inset."""
    W, D, H = kit.W, kit.D, kit.H
    frame = kit.slot("frame", "body", "SmoothPlastic")
    glass = kit.slot("glass", "#BFD8E6", "Glass", transparency=0.45)
    metal = kit.slot("metal", "highlight", "Metal")
    wood = kit.slot("shelf", "contrast", "Wood")
    frame_h = 0.14
    top_z = H - frame_h / 2
    for y in (-D / 2 + 0.09, D / 2 - 0.09):
        kit.box(frame, (W, 0.18, frame_h), (0, y, top_z), bevel=0.04)
    for x in (-W / 2 + 0.09, W / 2 - 0.09):
        kit.box(frame, (0.18, D - 0.36, frame_h), (x, 0, top_z), bevel=0.04)
    kit.box(glass, (W - 0.36, D - 0.36, 0.05), (0, 0, H - 0.05), bevel=0.01)
    for side in (-1, 1):
        foot = (side * (W / 2 - 0.85), 0, 0.12)
        for y in (-1, 1):
            kit.tube(metal, [foot, (side * (W / 2 - 0.3), y * (D / 2 - 0.3), H - frame_h)], 0.065)
        kit.sphere(metal, 0.1, foot)
        kit.cylinder(metal, 0.17, 0.06, (foot[0], 0, 0.03))
    kit.tube(metal, [(-(W / 2 - 0.85), 0, 0.12), (W / 2 - 0.85, 0, 0.12)], 0.06)
    kit.box(wood, (W * 0.42, D * 0.45, 0.06), (0, 0, 0.21), bevel=0.02)


def modern_lamp(kit: Kit):
    """Arc Lamp: weighted base, sweeping steel arc, dome shade."""
    base = kit.slot("base", "body", "SmoothPlastic")
    metal = kit.slot("metal", "highlight", "Metal")
    shade = kit.slot("shade", "body", "SmoothPlastic")
    bulb = kit.slot("bulb", "secondary", "SmoothPlastic")
    kit.cylinder(base, 0.43, 0.18, (-0.22, 0, 0.09), bevel=0.04)
    kit.cylinder(metal, 0.45, 0.04, (-0.22, 0, 0.2))
    points = [(-0.38, 0, 0.2), (-0.38, 0, 3.3), (-0.3, 0, 4.15), (-0.05, 0, 4.62), (0.22, 0, 4.7), (0.3, 0, 4.48)]
    kit.tube(metal, points, 0.045, resolution=16)
    kit.sphere(shade, 0.34, (0.3, 0, 4.2), scale=(1, 1, 0.8))
    kit.torus(metal, 0.33, 0.025, (0.3, 0, 4.0))
    kit.sphere(bulb, 0.15, (0.3, 0, 3.97))


def modern_decor(kit: Kit):
    """Mono Sculpture: two asymmetric intersecting rings on a pedestal (Epic)."""
    body = kit.slot("pedestal", "body", "SmoothPlastic")
    metal = kit.slot("metal", "highlight", "Metal")
    ring = kit.slot("ring", "secondary", "SmoothPlastic")
    tan = kit.slot("ring2", "contrast", "Metal")
    glow = kit.slot("glow", "highlight", "Neon")
    kit.box(body, (1.2, 1.2, 1.0), (0, 0, 0.5), bevel=0.05)
    kit.box(metal, (1.32, 1.32, 0.08), (0, 0, 1.04), bevel=0.02)
    kit.box(glow, (1.22, 0.02, 0.04), (0, -0.61, 0.8), bevel=0.005)
    cap = 1.08
    kit.cylinder(metal, 0.08, 0.14, (-0.08, 0, cap + 0.07))
    kit.torus(ring, 0.6, 0.06, (-0.08, 0, cap + 0.66), rotation=(rad(90), 0, rad(25)))
    kit.torus(tan, 0.42, 0.05, (0.2, 0.05, cap + 0.55), rotation=(rad(65), rad(-35), 0))
    kit.sphere(glow, 0.09, (0.05, 0.02, cap + 0.6))


MODELS = {
    "modern_sofa": modern_sofa,
    "modern_bed": modern_bed,
    "modern_table": modern_table,
    "modern_lamp": modern_lamp,
    "modern_decor": modern_decor,
}
