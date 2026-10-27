"""Renders the 30-item lineup (6 style rows x 5 category columns) for art review.

Usage (repository root):
  blender -b --factory-startup -P tools/blender/lineup.py -- [--out DIR]

Writes lineup-all-30.png and lineup-<style>.png (default build/blender/lineup).
These are Blender renders of the source models, not Roblox Studio captures.
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

from fma import lib  # noqa: E402
from fma.models import MODELS  # noqa: E402

STYLES = ("Modern", "Gamer", "Rustic", "Minimalist", "Luxury", "Cozy")
CATEGORIES = ("Sofa", "Bed", "Table", "Lamp", "Decor")
SPACING_X, SPACING_Y = 9.0, 8.5


def parse_out(argv):
    args = argv[argv.index("--") + 1 :] if "--" in argv else []
    if "--out" in args:
        return Path(args[args.index("--out") + 1])
    return lib.REPO / "build" / "blender" / "lineup"


def frame(camera, objects, direction, margin=1.05):
    lo, hi = lib.bounds(objects)
    center = (lo + hi) / 2
    radius = (hi - lo).length / 2
    distance = radius / math.tan(camera.data.angle / 2) * margin
    camera.location = center + direction.normalized() * distance
    camera.rotation_euler = (center - camera.location).to_track_quat("-Z", "Y").to_euler()


def main():
    out = parse_out(sys.argv)
    out.mkdir(parents=True, exist_ok=True)
    lib.reset_scene()
    rows: dict[str, list] = {}
    for row, style in enumerate(STYLES):
        for column, category in enumerate(CATEGORIES):
            catalog_id = next(i for i, r in lib.CATALOG.items() if r["style"] == style and r["category"] == category)
            before = set(bpy.context.scene.objects)
            MODELS[catalog_id](lib.Kit(catalog_id))
            created = [o for o in bpy.context.scene.objects if o not in before]
            offset = Vector(((column - 2) * SPACING_X, row * SPACING_Y, 0))
            for obj in created:
                obj.location += offset
            bpy.context.view_layer.update()
            rows.setdefault(style, []).extend(o for o in created if o.type == "MESH")
    every = [o for objs in rows.values() for o in objs]
    lib.setup_preview(lib.Kit("modern_sofa"), every)
    scene = bpy.context.scene
    scene.render.resolution_x, scene.render.resolution_y = 1600, 1100
    camera = scene.camera
    frame(camera, every, Vector((0.3, -1.0, 1.15)), margin=0.98)
    lib.render(out / "lineup-all-30.png")
    scene.render.resolution_x, scene.render.resolution_y = 1600, 700
    for style, objects in rows.items():
        # Only this style row is rendered, so neighbours never leak into the frame.
        for other_style, other_objects in rows.items():
            for obj in other_objects:
                obj.hide_render = other_style != style
        frame(camera, objects, Vector((0.0, -1.0, 0.55)), margin=1.12)
        lib.render(out / f"lineup-{style.lower()}.png")
    print(f"[fma] lineup written to {out}")


main()
