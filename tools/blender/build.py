"""Builds furniture meshes in Blender, exports FBX + slot manifest, renders previews.

Usage (repository root):
  blender -b --factory-startup -P tools/blender/build.py -- [ids...] [--out DIR] [--no-render]

With no ids, builds every registered model. Output (default build/blender):
  <id>.fbx, <id>.json (slots, triangles, measured bounds), previews/<id>.png
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from fma import lib  # noqa: E402
from fma.models import MODELS  # noqa: E402

# Roblox MeshPart hard limit is 20k triangles per mesh; keep items far below.
TRIANGLE_BUDGET = 12000
# Decimation aims a little below the budget so rounding never trips the check.
DECIMATE_TARGET = 10000
BOUNDS_TOLERANCE = lib.CONFIG["visual"]["boundsToleranceRatio"]
MIN_FILL = lib.CONFIG["visual"]["boundsMinFillRatio"]


def parse_args(argv: list[str]):
    args = argv[argv.index("--") + 1 :] if "--" in argv else []
    out = lib.REPO / "build" / "blender"
    render = True
    ids = []
    i = 0
    while i < len(args):
        if args[i] == "--out":
            out = Path(args[i + 1])
            i += 2
            continue
        if args[i] == "--no-render":
            render = False
        else:
            ids.append(args[i])
        i += 1
    return ids or list(MODELS), out, render


def check(manifest: dict) -> list[str]:
    problems = []
    nominal, measured = manifest["nominalStuds"], manifest["measuredStuds"]
    for axis in ("W", "D", "H"):
        if measured[axis] > nominal[axis] * (1 + BOUNDS_TOLERANCE):
            problems.append(f"{axis} {measured[axis]} > nominal {nominal[axis]} +{BOUNDS_TOLERANCE:.0%}")
        if measured[axis] < nominal[axis] * MIN_FILL:
            problems.append(f"{axis} {measured[axis]} < {MIN_FILL:.0%} of nominal {nominal[axis]}")
    if measured["minZ"] < -0.01:
        problems.append(f"geometry below floor (minZ {measured['minZ']})")
    if manifest["triangles"] > TRIANGLE_BUDGET:
        problems.append(f"{manifest['triangles']} triangles > budget {TRIANGLE_BUDGET}")
    return problems


def main():
    ids, out, render = parse_args(sys.argv)
    failures = 0
    for catalog_id in ids:
        lib.reset_scene()
        kit = lib.Kit(catalog_id)
        MODELS[catalog_id](kit)
        baked = lib.bake_slots(kit)
        lib.decimate_to_budget(baked, DECIMATE_TARGET)
        manifest = lib.export(kit, baked, out)
        problems = check(manifest)
        failures += bool(problems)
        status = "PASS" if not problems else "FAIL: " + "; ".join(problems)
        m = manifest["measuredStuds"]
        print(f"[fma] {catalog_id}: {len(baked)} meshparts, {manifest['triangles']} tris, "
              f"{m['W']}x{m['D']}x{m['H']} studs -> {status}")
        if render:
            lib.setup_preview(kit, baked)
            lib.render(out / "previews" / f"{catalog_id}.png")
    print(f"[fma] done: {len(ids)} items, {failures} failures")
    if failures:
        sys.exit(1)


main()
