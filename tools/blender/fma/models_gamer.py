"""Gamer: crisp chamfered "pixel" forms with hue-cycling RGB Neon accents
(rgbN slots; each becomes its own MeshPart with a phase offset).
Palette: body = near-black, secondary = indigo, highlight = cyan, contrast = violet.
Axes: X = width, -Y = front, Z = up; origin at the floor-contact center."""

from __future__ import annotations

import math

from .lib import Kit

rad = math.radians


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

def gamer_bed(kit: Kit):
    """Neon Pod Bed: angled pod wings, RGB headboard strips and floor underglow (Rare)."""
    W, D = kit.W, kit.D
    frame = kit.slot("frame", "body", "SmoothPlastic")
    mattress = kit.slot("mattress", "secondary", "Fabric")
    stripe = kit.slot("stripe", "contrast", "SmoothPlastic")
    pillow = kit.slot("pillow", "contrast", "Fabric")
    blanket = kit.slot("blanket", "body", "Fabric")
    accent = kit.slot("accent", "highlight", "Fabric")
    rgb = [kit.slot(f"rgb{i}", "highlight", "Neon", rgb_phase=i / 3) for i in range(3)]
    rail_h = 0.6
    kit.box(rgb[0], (W - 0.42, D - 0.42, 0.08), (0.2, 0, 0.04), bevel=0.02)
    kit.box(frame, (W - 0.5, D - 0.5, 0.25), (0.2, 0, 0.205), bevel=0.04)
    for y in (-D / 2 + 0.15, D / 2 - 0.15):
        kit.box(frame, (W - 0.4, 0.3, rail_h), (0.2, y, 0.12 + rail_h / 2), bevel=0.06)
        kit.box(stripe, (W - 0.6, 0.03, 0.06), (0.25, y + (0.165 if y > 0 else -0.165), 0.12 + rail_h * 0.7), bevel=0.01)
    kit.box(frame, (0.3, D, rail_h + 0.15), (W / 2 - 0.15, 0, 0.12 + (rail_h + 0.15) / 2), bevel=0.06)
    kit.cushion(mattress, (W - 1.0, D - 0.6, 0.42), (0.15, 0, 0.72 + 0.21), puff=0.18)
    kit.box(frame, (0.4, D, 2.05), (-W / 2 + 0.2, 0, 1.025), bevel=0.08)
    for side in (-1, 1):
        kit.box(frame, (0.95, 0.28, 1.65), (-W / 2 + 0.75, side * (D / 2 - 0.16), 0.95), bevel=0.07,
                rotation=(0, 0, rad(-side * 12)))
    for i in range(2):
        kit.box(rgb[i + 1], (0.05, D - 0.5, 0.14), (-W / 2 + 0.43, 0, 1.7 - i * 0.32), bevel=0.015)
    kit.box(stripe, (0.05, D - 0.5, 0.1), (-W / 2 + 0.43, 0, 1.06), bevel=0.015)
    for y in (-D / 4, D / 4):
        kit.cushion(pillow, (0.62, D / 2 - 0.5, 0.32), (-W / 2 + 0.9, y, 1.28), puff=0.45,
                    rotation=(0, rad(-12), 0))
    kit.cushion(blanket, (2.6, D - 0.48, 0.1), (W / 2 - 1.75, 0, 1.17), puff=0.45)
    kit.cushion(accent, (0.2, D - 0.46, 0.11), (W / 2 - 2.2, 0, 1.18), puff=0.45)


def gamer_table(kit: Kit):
    """Arena Desk: console desk with RGB edge, cable channel and monitor riser."""
    W, D = kit.W, kit.D
    top = kit.slot("top", "body", "SmoothPlastic")
    leg = kit.slot("leg", "secondary", "SmoothPlastic")
    brace = kit.slot("brace", "contrast", "SmoothPlastic")
    button = kit.slot("buttons", "highlight", "SmoothPlastic")
    channel = kit.slot("channel", "body", "SmoothPlastic", shade=-0.3)
    rgb = [kit.slot(f"rgb{i}", "highlight", "Neon", rgb_phase=i / 3) for i in range(3)]
    top_z = 1.85
    kit.box(top, (W, D, 0.15), (0, 0, top_z), bevel=0.04)
    kit.box(rgb[0], (W - 0.04, 0.05, 0.07), (0, -D / 2 - 0.02, top_z), bevel=0.015)
    for side in (-1, 1):
        x = side * (W / 2 - 0.25)
        kit.box(leg, (0.16, D - 0.4, top_z - 0.175), (x, 0, (top_z - 0.075 + 0.1) / 2), bevel=0.04)
        kit.box(top, (0.4, D, 0.1), (x, 0, 0.05), bevel=0.03)
        kit.box(brace, (0.12, 0.55, 0.12), (x - side * 0.14, D / 2 - 0.5, top_z - 0.38), bevel=0.03,
                rotation=(rad(45), 0, 0))
    kit.box(channel, (W - 0.9, 0.3, 0.22), (0, D / 2 - 0.3, top_z - 0.19), bevel=0.04)
    kit.box(rgb[1], (W - 0.95, 0.04, 0.04), (0, D / 2 - 0.47, top_z - 0.3), bevel=0.01)
    riser_top = top_z + 0.075 + 0.3
    for x in (-0.7, 0.7):
        kit.box(leg, (0.3, 0.4, 0.3), (x, D / 2 - 0.45, top_z + 0.075 + 0.15), bevel=0.04)
    kit.box(top, (W * 0.55, 0.65, 0.12), (0, D / 2 - 0.45, riser_top + 0.06), bevel=0.03)
    kit.box(rgb[2], (W * 0.55, 0.03, 0.05), (0, D / 2 - 0.79, riser_top + 0.06), bevel=0.01)
    kit.box(leg, (0.8, 0.5, 0.14), (-W / 2 + 1.0, -0.45, top_z + 0.145), bevel=0.05)
    for x in (-W / 2 + 0.8, -W / 2 + 1.2):
        kit.cylinder(button, 0.06, 0.05, (x, -0.45, top_z + 0.24))


def gamer_lamp(kit: Kit):
    """Pulse Light: hexagonal cage around an RGB pulse column (Epic)."""
    body = kit.slot("body", "body", "SmoothPlastic")
    band = kit.slot("band", "secondary", "SmoothPlastic")
    cage = kit.slot("cage", "body", "Metal")
    rgb = [kit.slot(f"rgb{i}", "highlight", "Neon", rgb_phase=i / 3) for i in range(3)]
    kit.cylinder(body, 0.62, 0.25, (0, 0, 0.125), vertices=6, bevel=0.04)
    kit.cylinder(rgb[0], 0.55, 0.06, (0, 0, 0.28), vertices=6, bevel=0.01)
    bottom, top = 0.31, 4.5
    kit.cylinder(rgb[1], 0.19, top - bottom, (0, 0, (bottom + top) / 2), vertices=16, bevel=0.0)
    for i in range(6):
        angle = rad(60 * i)
        kit.box(cage, (0.09, 0.09, top - bottom), (math.cos(angle) * 0.5, math.sin(angle) * 0.5, (bottom + top) / 2),
                bevel=0.02)
    for z in (1.4, 2.6, 3.8):
        kit.cylinder(band, 0.56, 0.1, (0, 0, z), vertices=6, bevel=0.02)
    kit.cylinder(body, 0.62, 0.2, (0, 0, top + 0.1), vertices=6, bevel=0.04)
    kit.cylinder(rgb[2], 0.32, 0.06, (0, 0, top + 0.23), vertices=6, bevel=0.01)


def gamer_decor(kit: Kit):
    """Holo Totem: stepped base, RGB pylons, holo plates and a floating crystal (Legendary)."""
    body = kit.slot("body", "body", "SmoothPlastic")
    secondary = kit.slot("secondary", "secondary", "SmoothPlastic")
    pylon = kit.slot("pylon", "contrast", "SmoothPlastic")
    spine = kit.slot("spine", "secondary", "Metal")
    holo = kit.slot("holo", "highlight", "Glass", transparency=0.35)
    orbit = kit.slot("orbit", "contrast", "SmoothPlastic")
    rgb0 = kit.slot("rgb0", "highlight", "Neon", rgb_phase=0.0)
    rgb1 = kit.slot("rgb1", "highlight", "Neon", rgb_phase=0.5)
    crystal = kit.slot("crystal", "highlight", "Neon")  # Legendary idle part.
    z = 0.0
    for size, slot_name in ((1.8, body), (1.4, secondary), (1.0, body)):
        kit.box(slot_name, (size, size, 0.22), (0, 0, z + 0.11), bevel=0.04)
        z += 0.22
    kit.box(rgb0, (1.42, 1.42, 0.04), (0, 0, 0.44), bevel=0.01)
    for x in (-0.75, 0.75):
        for y in (-0.75, 0.75):
            kit.box(pylon, (0.16, 0.16, 0.5), (x, y, 0.47), bevel=0.03)
            kit.sphere(rgb1, 0.075, (x, y, 0.79), segments=12)
    kit.cylinder(spine, 0.17, 1.25, (0, 0, z + 0.625), vertices=6, bevel=0.02)
    for i, (height, size) in enumerate(((1.0, 1.1), (1.4, 0.85), (1.75, 0.6))):
        kit.box(holo, (size, size, 0.04), (0, 0, height), bevel=0.01, rotation=(0, 0, rad(45 + i * 15)))
    kit.torus(orbit, 0.62, 0.035, (0, 0, 2.1))
    kit.gem(crystal, 0.27, (0, 0, 2.1))


MODELS = {
    "gamer_sofa": gamer_sofa,
    "gamer_bed": gamer_bed,
    "gamer_table": gamer_table,
    "gamer_lamp": gamer_lamp,
    "gamer_decor": gamer_decor,
}
