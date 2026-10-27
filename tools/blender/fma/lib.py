"""Modeling kit for Flip My Apartment furniture, run inside Blender (bpy).

Conventions (match the procedural Roblox builders):
- 1 Blender unit = 1 Roblox stud. Origin = floor-contact center of the item.
- Blender axes: X = width, -Y = front, Z = up (exported to Roblox Y-up).
- Every mesh is tagged with a *slot*. A slot becomes one Roblox MeshPart,
  because a MeshPart has a single Color + Material. Slot colors resolve from
  GameConfig style palettes, so Roblox keeps config-driven colors and the
  rarity/RGB systems keep working.
"""

from __future__ import annotations

import json
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

REPO = Path(__file__).resolve().parents[3]
CONFIG = json.loads((REPO / "data" / "game-config.seed.json").read_text(encoding="utf-8"))
CATALOG = {row["id"]: row for row in json.loads((REPO / "data" / "furniture-catalog.seed.json").read_text(encoding="utf-8"))}

# Must equal Primitives.AUTHORED_STUDS_PER_METER: meshes are authored at this
# scale and the game scales them to GameConfig.placement.studsPerMeter (ADR-0009).
AUTHORED_STUDS_PER_METER = 3.0

SWATCH_INDEX = {"body": 0, "secondary": 1, "highlight": 2, "contrast": 3}

# Roblox material per slot kind; preview shading approximates it.
MATERIALS = {
    "Fabric": {"roughness": 0.92, "metallic": 0.0},
    "SmoothPlastic": {"roughness": 0.45, "metallic": 0.0},
    "Wood": {"roughness": 0.65, "metallic": 0.0},
    "WoodPlanks": {"roughness": 0.7, "metallic": 0.0},
    "Metal": {"roughness": 0.28, "metallic": 1.0},
    "Glass": {"roughness": 0.05, "metallic": 0.0},
    "Neon": {"roughness": 0.5, "metallic": 0.0},
}


def hex_to_rgb(value: str) -> tuple[float, float, float]:
    value = value.lstrip("#")
    srgb = [int(value[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    # Blender colors are linear.
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb)


class Kit:
    """Builds one furniture item. Each helper returns the created object."""

    def __init__(self, catalog_id: str):
        self.id = catalog_id
        self.row = CATALOG[catalog_id]
        meters = CONFIG["placement"]["dimensionMetersByCategory"][self.row["category"]]
        # Authored scale (Primitives.AUTHORED_STUDS_PER_METER); the game scales at runtime.
        scale = AUTHORED_STUDS_PER_METER
        self.W, self.D, self.H = meters[0] * scale, meters[1] * scale, meters[2] * scale
        self.palette = CONFIG["visual"]["colorsByStyle"][self.row["style"]]
        self.slots: dict[str, dict] = {}
        self._materials: dict[str, bpy.types.Material] = {}

    # Slots -----------------------------------------------------------------

    def slot(self, name: str, color: str, material: str, *, rgb_phase: float | None = None,
             transparency: float = 0.0, shade: float = 0.0) -> str:
        """Declare a slot. `color` is a swatch name (body/secondary/highlight/contrast)
        or a #RRGGBB literal; `shade` darkens (<0) or lightens (>0) it like kit.darken."""
        self.slots[name] = {
            "color": color,
            "material": material,
            "rgbPhase": rgb_phase,
            "transparency": transparency,
            "shade": shade,
        }
        return name

    def slot_rgb(self, name: str) -> tuple[float, float, float]:
        spec = self.slots[name]
        color = spec["color"]
        hex_value = self.palette[SWATCH_INDEX[color]] if color in SWATCH_INDEX else color
        rgb = hex_to_rgb(hex_value)
        shade = spec["shade"]
        target = (1.0, 1.0, 1.0) if shade > 0 else (0.0, 0.0, 0.0)
        return tuple(c + (t - c) * abs(shade) for c, t in zip(rgb, target))

    def material_for(self, slot_name: str) -> bpy.types.Material:
        if slot_name in self._materials:
            return self._materials[slot_name]
        spec = self.slots[slot_name]
        mat = bpy.data.materials.new(f"{self.id}__{slot_name}")
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        rgb = self.slot_rgb(slot_name)
        if spec["rgbPhase"] is not None:
            import colorsys
            rgb = colorsys.hsv_to_rgb(spec["rgbPhase"], CONFIG["visual"]["rgbSaturation"], 1.0)
        bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
        props = MATERIALS[spec["material"]]
        bsdf.inputs["Roughness"].default_value = props["roughness"]
        bsdf.inputs["Metallic"].default_value = props["metallic"]
        if spec["material"] == "Neon":
            bsdf.inputs["Emission Color"].default_value = (*rgb, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 6.0
        if spec["material"] == "Glass" or spec["transparency"] > 0:
            bsdf.inputs["Transmission Weight"].default_value = 0.9 if spec["material"] == "Glass" else 0.0
            bsdf.inputs["Alpha"].default_value = 1.0 - spec["transparency"] * 0.6
            mat.surface_render_method = "BLENDED"
        self._materials[slot_name] = mat
        return mat

    def _finish(self, obj: bpy.types.Object, slot_name: str, smooth_angle: float = 35.0) -> bpy.types.Object:
        obj["slot"] = slot_name
        obj.data.materials.clear()
        obj.data.materials.append(self.material_for(slot_name))
        bpy.context.view_layer.objects.active = obj
        for other in bpy.context.selected_objects:
            other.select_set(False)
        obj.select_set(True)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth_angle))
        return obj

    # Primitives ------------------------------------------------------------

    def box(self, slot: str, size, center, *, bevel: float = 0.04, segments: int = 3,
            rotation=(0.0, 0.0, 0.0), subsurf: int = 0) -> bpy.types.Object:
        """Rounded box. `bevel` in studs (clamped to the smallest half-extent)."""
        bpy.ops.mesh.primitive_cube_add(size=1, location=center, rotation=rotation)
        obj = bpy.context.object
        obj.scale = size
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        width = min(bevel, min(size) * 0.49)
        if width > 0:
            mod = obj.modifiers.new("Bevel", "BEVEL")
            mod.width = width
            mod.segments = segments
            mod.limit_method = "NONE"
        if subsurf:
            sub = obj.modifiers.new("Subsurf", "SUBSURF")
            sub.levels = subsurf
            sub.render_levels = subsurf
        return self._finish(obj, slot)

    def cushion(self, slot: str, size, center, *, puff: float = 0.35, rotation=(0.0, 0.0, 0.0)):
        """Soft upholstered volume: heavy bevel + subdivision (pillows, seats)."""
        bevel = min(size) * puff
        return self.box(slot, size, center, bevel=bevel, segments=2, rotation=rotation, subsurf=2)

    def cylinder(self, slot: str, radius: float, depth: float, center, *, axis: str = "Z",
                 bevel: float = 0.02, vertices: int = 32, radius_top: float | None = None):
        rot = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
        if radius_top is None:
            bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth,
                                                location=center, rotation=rot)
        else:
            bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius, radius2=radius_top,
                                            depth=depth, location=center, rotation=rot)
        obj = bpy.context.object
        if bevel > 0:
            mod = obj.modifiers.new("Bevel", "BEVEL")
            mod.width = min(bevel, radius * 0.45, depth * 0.45)
            mod.segments = 3
            mod.limit_method = "ANGLE"
        return self._finish(obj, slot, smooth_angle=50)

    def sphere(self, slot: str, radius: float, center, *, scale=(1.0, 1.0, 1.0), segments: int = 24):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=segments // 2,
                                             radius=radius, location=center)
        obj = bpy.context.object
        obj.scale = scale
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        return self._finish(obj, slot, smooth_angle=80)

    def gem(self, slot: str, radius: float, center, *, subdivisions: int = 1):
        """Faceted crystal (icosphere, flat shaded)."""
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=radius, location=center)
        obj = bpy.context.object
        obj["slot"] = slot
        obj.data.materials.append(self.material_for(slot))
        return obj

    def torus(self, slot: str, major: float, minor: float, center, *, rotation=(0.0, 0.0, 0.0)):
        bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, location=center,
                                         rotation=rotation, major_segments=48, minor_segments=12)
        return self._finish(bpy.context.object, slot, smooth_angle=80)

    def tube(self, slot: str, points, radius: float, *, resolution: int = 12):
        """Round tube along a polyline/curve (legs, arcs, rails)."""
        curve = bpy.data.curves.new(f"{self.id}_tube", "CURVE")
        curve.dimensions = "3D"
        curve.bevel_depth = radius
        curve.bevel_resolution = 4
        curve.use_fill_caps = True
        spline = curve.splines.new("BEZIER")
        spline.bezier_points.add(len(points) - 1)
        for bp, p in zip(spline.bezier_points, points):
            bp.co = p
            bp.handle_left_type = "AUTO"
            bp.handle_right_type = "AUTO"
        curve.resolution_u = resolution
        obj = bpy.data.objects.new(f"{self.id}_tube", curve)
        bpy.context.scene.collection.objects.link(obj)
        bpy.context.view_layer.objects.active = obj
        for other in bpy.context.selected_objects:
            other.select_set(False)
        obj.select_set(True)
        bpy.ops.object.convert(target="MESH")
        obj = bpy.context.object
        return self._finish(obj, slot, smooth_angle=60)

    def _grid_object(self, name: str, rows_of_points) -> bpy.types.Object:
        """Mesh from a 2D array of points (rows x cols) with quad faces."""
        mesh = bpy.data.meshes.new(name)
        verts = [p for row in rows_of_points for p in row]
        cols = len(rows_of_points[0])
        faces = []
        for r in range(len(rows_of_points) - 1):
            for c in range(cols - 1):
                a = r * cols + c
                faces.append((a, a + 1, a + cols + 1, a + cols))
        mesh.from_pydata(verts, [], faces)
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj

    def tufted_panel(self, slot: str, size, center, *, rows: int, cols: int, depth: float = 0.12,
                     button_slot: str | None = None, button_radius: float = 0.05, turn_z: float = 0.0):
        """Upholstered panel facing -Y with real diamond tufting: a dense front
        grid pulled in at diamond button points, given thickness and smoothed.
        Tagged keep_detail so budget decimation never flattens it."""
        sx, sy, sz = size
        buttons = []
        for r in range(rows):
            for c in range(cols):
                offset = 0.5 if r % 2 else 0.0
                if offset and c == cols - 1:
                    continue
                buttons.append((-sx / 2 + sx * (c + 0.5 + offset) / cols, -sz / 2 + sz * (r + 0.5) / rows))
        reach = min(sx / cols, sz / rows) * 0.8
        nx, nz = cols * 9, rows * 9
        grid = []
        for j in range(nz + 1):
            z = -sz / 2 + sz * j / nz
            row = []
            for i in range(nx + 1):
                x = -sx / 2 + sx * i / nx
                pull = 0.0
                for bx, bz in buttons:
                    d = math.hypot(x - bx, z - bz)
                    if d < reach:
                        pull = max(pull, (1 - d / reach) ** 1.6)
                # Edges roll back like a padded cushion.
                edge = min(x + sx / 2, sx / 2 - x, z + sz / 2, sz / 2 - z)
                roll = max(0.0, 1 - edge / (sy * 0.9)) ** 2
                row.append((x, -sy / 2 + depth * pull + sy * 0.45 * roll, z))
            grid.append(row)
        obj = self._grid_object(f"{self.id}_tufted", grid)
        obj.location = center
        obj.rotation_euler = (0.0, 0.0, turn_z)
        solid = obj.modifiers.new("Solidify", "SOLIDIFY")
        solid.thickness = sy
        solid.offset = -1
        obj["keep_detail"] = True
        self._finish(obj, slot, smooth_angle=80)
        if button_slot:
            cos_t, sin_t = math.cos(turn_z), math.sin(turn_z)
            for bx, bz in buttons:
                ly = -sy / 2 + depth * 0.8
                wx, wy = bx * cos_t - ly * sin_t, bx * sin_t + ly * cos_t
                self.sphere(button_slot, button_radius, (center[0] + wx, center[1] + wy, center[2] + bz),
                            segments=12)
        return obj

    def drape_over(self, slot: str, center_x: float, center_y: float, top_z: float, *,
                   radius: float, width: float, hang_inner: float, hang_outer: float,
                   thickness: float = 0.06, ripple: float = 0.025):
        """Cloth thrown over a rounded edge running along Y (e.g. a sofa arm):
        it wraps a half-circle of `radius` whose top is `top_z`, then hangs
        `hang_inner` / `hang_outer` studs on each side, with soft ripples."""
        cz = top_z - radius
        path = []
        for i in range(7):
            t = i / 6
            path.append((center_x - radius - 0.01, cz - hang_inner * (1 - t)))
        for i in range(1, 17):
            angle = math.pi - math.pi * i / 16
            path.append((center_x + math.cos(angle) * radius, cz + math.sin(angle) * radius))
        for i in range(1, 9):
            t = i / 8
            path.append((center_x + radius + 0.04 * t, cz - hang_outer * t))
        ny = 14
        grid = []
        for j in range(ny + 1):
            y = center_y - width / 2 + width * j / ny
            row = []
            for k, (x, z) in enumerate(path):
                wave = math.sin(j * 1.7 + k * 0.6) * ripple
                hem = ripple * 1.5 if j in (0, ny) else 0.0
                row.append((x + wave * 0.5, y, z + wave - hem * 0.3))
            grid.append(row)
        obj = self._grid_object(f"{self.id}_drape", grid)
        solid = obj.modifiers.new("Solidify", "SOLIDIFY")
        solid.thickness = thickness
        solid.offset = 1
        # Thin open cloth decimates into spikes; it is light by construction instead.
        obj["keep_detail"] = True
        return self._finish(obj, slot, smooth_angle=80)


# Scene, export and preview ------------------------------------------------

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def bake_slots(kit: Kit) -> list[bpy.types.Object]:
    """Applies modifiers and joins all meshes of each slot into one object
    named `<slot>`; returns them. One object = one future Roblox MeshPart."""
    by_slot: dict[str, list] = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type == "MESH" and "slot" in obj:
            by_slot.setdefault(obj["slot"], []).append(obj)
    baked = []
    for slot_name, objects in by_slot.items():
        for obj in objects:
            bpy.context.view_layer.objects.active = obj
            for mod in list(obj.modifiers):
                bpy.ops.object.modifier_apply(modifier=mod.name)
            # Bake transforms so every slot mesh lives in item space (identity object).
            with bpy.context.temp_override(active_object=obj, selected_editable_objects=[obj],
                                           selected_objects=[obj]):
                bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        with bpy.context.temp_override(active_object=objects[0], selected_editable_objects=objects,
                                       selected_objects=objects):
            bpy.ops.object.join()
        joined = objects[0]
        joined.name = slot_name
        joined.data.name = f"{kit.id}__{slot_name}"
        baked.append(joined)
    return baked


def decimate_to_budget(objects, budget: int) -> None:
    """Collapse-decimates the heaviest slots until the item fits `budget`
    triangles. Small slots (< 400 tris) are never touched, so details stay crisp."""
    total = triangle_count(objects)
    if total <= budget:
        return
    heavy = [o for o in objects if triangle_count([o]) >= 400 and not o.get("keep_detail")]
    heavy_total = sum(triangle_count([o]) for o in heavy)
    ratio = max(0.1, (budget - (total - heavy_total)) / heavy_total)
    for obj in heavy:
        bpy.context.view_layer.objects.active = obj
        mod = obj.modifiers.new("Decimate", "DECIMATE")
        mod.ratio = ratio
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)


def triangle_count(objects) -> int:
    return sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objects)


def bounds(objects):
    """World-space bounds from actual vertices (local bound_box overestimates
    rotated objects)."""
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objects:
        for vertex in o.data.vertices:
            world = o.matrix_world @ vertex.co
            lo = Vector(map(min, lo, world))
            hi = Vector(map(max, hi, world))
    return lo, hi


def export(kit: Kit, objects, out_dir: Path) -> dict:
    out_dir.mkdir(parents=True, exist_ok=True)
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in objects:
        o.select_set(True)
    fbx_path = out_dir / f"{kit.id}.fbx"
    bpy.ops.export_scene.fbx(
        filepath=str(fbx_path),
        use_selection=True,
        object_types={"MESH"},
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="-Z",
        axis_up="Y",
        mesh_smooth_type="FACE",
        use_mesh_modifiers=True,
        add_leaf_bones=False,
        bake_anim=False,
    )
    lo, hi = bounds(objects)
    manifest = {
        "catalogId": kit.id,
        "style": kit.row["style"],
        "category": kit.row["category"],
        "rarity": kit.row["rarity"],
        "nominalStuds": {"W": round(kit.W, 3), "D": round(kit.D, 3), "H": round(kit.H, 3)},
        "measuredStuds": {"W": round(hi.x - lo.x, 3), "D": round(hi.y - lo.y, 3), "H": round(hi.z - lo.z, 3),
                          "minZ": round(lo.z, 3)},
        "triangles": triangle_count(objects),
        "slots": {
            o.name: {
                **kit.slots[o.name],
                "triangles": triangle_count([o]),
                "minZ": round(bounds([o])[0].z, 3),
                "maxZ": round(bounds([o])[1].z, 3),
            }
            for o in objects
        },
    }
    (out_dir / f"{kit.id}.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    return manifest


def setup_preview(kit: Kit, objects):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = 900
    scene.render.resolution_y = 700
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.035, 0.04, 0.05, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
    scene.world = world

    lo, hi = bounds(objects)
    center = (lo + hi) / 2
    radius = (hi - lo).length / 2

    # Floor
    bpy.ops.mesh.primitive_plane_add(size=radius * 12, location=(center.x, center.y, 0))
    floor = bpy.context.object
    fmat = bpy.data.materials.new("floor")
    fmat.use_nodes = True
    fmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.09, 0.1, 0.12, 1)
    fmat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.6
    floor.data.materials.append(fmat)

    def area(name, loc, energy, size, color=(1, 1, 1)):
        light = bpy.data.lights.new(name, "AREA")
        light.energy = energy * radius * radius
        light.size = size * radius
        light.color = color
        obj = bpy.data.objects.new(name, light)
        scene.collection.objects.link(obj)
        obj.location = center + Vector(loc) * radius
        direction = center - obj.location
        obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    area("key", (-1.6, -2.2, 2.2), 260, 1.6, (1.0, 0.96, 0.9))
    area("fill", (2.4, -1.4, 1.0), 90, 2.0, (0.85, 0.9, 1.0))
    area("rim", (0.6, 2.6, 2.4), 200, 1.2)

    cam_data = bpy.data.cameras.new("cam")
    cam_data.lens = 50
    cam = bpy.data.objects.new("cam", cam_data)
    scene.collection.objects.link(cam)
    view_dir = Vector((0.55, -1.0, 0.42)).normalized()
    distance = radius / math.tan(cam_data.angle / 2) * 1.08
    cam.location = center + view_dir * distance
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    # Bloom-like glow for Neon via compositor glare.
    scene.use_nodes = True
    tree = scene.node_tree
    tree.nodes.clear()
    rl = tree.nodes.new("CompositorNodeRLayers")
    glare = tree.nodes.new("CompositorNodeGlare")
    # Blender 4.5 moved glare options to sockets; support both layouts.
    if hasattr(glare, "glare_type"):
        glare.glare_type = "FOG_GLOW"
    for key, value in (("threshold", 1.2), ("Threshold", 1.2)):
        if hasattr(glare, key):
            setattr(glare, key, value)
        elif key in glare.inputs:
            glare.inputs[key].default_value = value
    comp = tree.nodes.new("CompositorNodeComposite")
    tree.links.new(rl.outputs["Image"], glare.inputs["Image"])
    tree.links.new(glare.outputs["Image"], comp.inputs["Image"])


def render(path: Path):
    scene = bpy.context.scene
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
