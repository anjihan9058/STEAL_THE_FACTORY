"""Builds the environment models that use CC0 modules, next to the project's own moving and hero parts.

    lune run tools/build/export_models build/models.json
    python3 tools/blender/build_kit.py [--ids Shed01,stage_3] [--picture build/kit]

Modules: Quaternius, Ultimate Modular Sci-Fi Pack (CC0), kept unchanged in art/source/quaternius_scifi.
Each recipe keeps some parts of the project's model, drops others and puts modules in their place. Colours are
replaced by the project palette. The two simpler levels stay the project's own. Files are version 02 of the same id,
with the same part names as version 01, so the game can use either.
"""
import argparse
import csv
import hashlib
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402  (first: makes bmesh available)
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import build_meshes as base  # noqa: E402

PACK = os.path.join(base.ROOT, "art", "source", "quaternius_scifi")
VERSION = 2
LEAST = 0.55  # large modules keep at least this share of their triangles
LARGE = 600
# Pack material: (palette colour, finish)
PAINT = {
    "Main": ("porcelain", ""),
    "Accent": ("orange", ""),
    "DarkGrey": ("slate", ""),
    "DarkAccent": ("brass", ""),
    "Black": ("navy", ""),
    "Light": ("cyan", "neon"),
    "Glass": ("sky", "glass"),
    "Pipes": ("steel", ""),
}
# Wall windows have the factory right behind them, so their panes are solid.
ENV = {"Main": ("env:a", ""), "Accent": ("env:b", ""), "DarkGrey": ("navy", ""), "Glass": ("sky", "")}
SKIN = {"Main": ("a", ""), "Accent": ("b", "")}
WALL = {**SKIN, "Glass": ("sky", "")}


def put(module, x, y, z, sx, sy=None, sz=None, turn=180, joint="root", paint=None):
    """The pack faces +Z and the game faces -Z, hence the half turn."""
    return dict(module=module, at=(x, y, z), scale=(sx, sy or sx, sz or sx), turn=turn, joint=joint, paint={**PAINT, **(paint or {})})


def outpost(accent, *more):
    return [put("Props_Base", 0, 0.06, 0, 6.5, 1.0, 6.5, paint={"Accent": (accent, "")}), *more]


# id: (group, own parts that are dropped from the nearest level, modules)
RECIPES = {
    "Shed01": ("landmarks", [10, 11, 12, 13, 16, 17, 18, 19], [
        put("ThreeWindows_Wall_SideB", -9.4, 0, -2.8, 2.5, 2.257, 0.8, paint=ENV),
        put("DoorDouble_Wall_SideB", 0, 0, -2.8, 2.25, 2.257, 0.8, paint=ENV),
        put("ThreeWindows_Wall_SideB", 9.4, 0, -2.8, 2.5, 2.257, 0.8, paint=ENV),
        put("Column_1", -14.7, 0, -2.5, 1.9, 2.25, 1.9, paint={"Main": ("env:b", "")}),
        put("Column_1", 14.7, 0, -2.5, 1.9, 2.25, 1.9, paint={"Main": ("env:b", "")}),
    ]),
    "Cover01": ("landmarks", range(9), [put("Props_CrateLong", 0, 0, 0, 4.9, 5.2, 2.66, paint={"DarkAccent": ("mint", "")})]),
    "Desk01": ("landmarks", [0, 4, 5], [
        put("Props_CrateLong", 0, 0, 0, 3.95, 3.9, 2.75, paint={"Accent": ("mint", ""), "DarkAccent": ("violet", "")}),
        put("Props_Vessel_Short", -1.9, 3.2, -0.3, 2.9, paint={"Main": ("cyan", "glass")}),
        put("Props_Vessel_Short", 1.8, 3.2, -0.3, 3.4, 2.6, 3.4, paint={"Main": ("magenta", "glass")}),
    ]),
    "Kiosk01": ("landmarks", range(7), [
        put("Props_ComputerSmall", 0, 0, 0.3, 5.3, 4.1, 4.6, paint={"Black": ("cyan", "neon"), "DarkAccent": ("danger", "")}),
    ]),
    "Node1": ("landmarks", [1, 2, 15, 16], outpost(
        "gold",
        put("Props_CrateLong", 0, 0.3, 6, 4.3, 5.3, 3.4, paint={"Accent": ("gold", ""), "DarkAccent": ("mint", "")}),
    )),
    "Node2": ("landmarks", [1, 2, 15, 16], outpost(
        "danger",
        put("Props_Shelf_Tall", 0, 0.3, 6.2, 2.95, 1.75, 2.2, paint={"Accent": ("danger", ""), "Main": ("slate", "")}),
    )),
    "Node3": ("landmarks", [1, 2, 15], outpost(
        "violet",
        put("Props_Teleporter_1", 0, 0.3, 6.2, 4.3, 3.9, 4.3, paint={"Accent": ("violet", "")}),
    )),
    "Practice01": ("landmarks", [0], [put("Props_Base", 0, 0, 0, 2.1, 1.05, 2.1)]),
    "stage_1": ("decor", [], [
        put("RoofTile_Vents", -8, 12.2, 0.5, 2.3, 4, 1.35, paint=SKIN),
        put("Details_Cylinder_Long", 5.5, 11.9, 0.4, 4.6, 4, 4, paint={"Accent": ("b", ""), "DarkAccent": ("navy", "")}),
        put("Props_Vessel_Tall", -1.6, 10.5, 0.4, 7, 3.4, 7, paint=SKIN),
        put("Props_Vessel_Tall", 1.0, 10.5, 0.4, 7, 2.6, 7, paint=SKIN),
    ]),
    "stage_2": ("decor", [0, 1], [
        put("Column_3", 7, 10.4, 0, 4.2, 1.75, 4.2, paint=SKIN),
        put("Props_Vessel_Tall", 3.2, 10.4, 0.3, 8, 4.4, 8, paint=SKIN),
    ]),
    "stage_3": ("decor", [2, 3, 4, 5, 6], [
        put("ThreeWindows_Wall_SideB", -7.33, 10.3, -2.1, 1.833, 1.47, 0.8, paint=WALL),
        put("LongWindow_Wall_SideB", 0, 10.3, -2.1, 1.833, 1.47, 0.8, paint=WALL),
        put("ThreeWindows_Wall_SideB", 7.33, 10.3, -2.1, 1.833, 1.47, 0.8, paint=WALL),
    ]),
    "stage_4": ("decor", [0, 1, 17, 18, 19, 20], [
        put("Props_Pod", 0, 10.4, 0, 5.6, 2.05, 5.6, paint=SKIN),
        put("Props_Vessel_Tall", -10, 10.4, 0, 9, 5.6, 9, paint=SKIN),
        put("Props_Vessel_Tall", 10, 10.4, 0, 9, 5.6, 9, paint=SKIN),
    ]),
    "stage_5": ("decor", [0, 6, 12], [
        put("Props_Base", -9, 16.9, 1, 2.95, 4, 2.95, joint="isle1", paint=SKIN),
        put("Props_Base", 0, 20.1, 0, 2.95, 4, 2.95, joint="isle2", paint=SKIN),
        put("Props_Base", 9, 17.1, 1, 2.95, 4, 2.95, joint="isle3", paint=SKIN),
    ]),
    "stage_6": ("decor", [0], [
        put("Column_3", 0, 10.4, 0, 5.4, 2.5, 5.4, paint=SKIN),
        put("Props_Base", 0, 10.4, 0, 3.4, 5, 3.4, paint=SKIN),
    ]),
    "stage_7": ("decor", [0], [put("Props_Teleporter_1", 0, 10.3, 0, 7.4, 4, 7.4, paint={"Main": ("b", ""), "Accent": ("amber", "")})]),
    "stage_8": ("decor", [0], [put("Props_Teleporter_2", 0, 10.3, 0, 7.4, 4, 7.4, paint={"Main": ("a", ""), "Accent": ("b", "")})]),
}


def read_module(name):
    """Returns (vertices, [(material, corner indices, file normal)]). A small reader keeps add-ons out of this."""
    points, normals, faces, paint = [], [], [], ""
    with open(os.path.join(PACK, name + ".obj"), encoding="utf-8") as source:
        for line in source:
            words = line.split()
            if not words:
                continue
            if words[0] == "v":
                points.append(Vector(map(float, words[1:4])))
            elif words[0] == "vn":
                normals.append(Vector(map(float, words[1:4])))
            elif words[0] == "usemtl":
                paint = words[1].split(".")[0]
            elif words[0] == "f":
                corners = [word.split("/") for word in words[1:]]
                normal = sum((normals[int(c[2]) - 1] for c in corners), Vector()) if len(corners[0]) > 2 and corners[0][2] else None
                faces.append((paint, [int(c[0]) - 1 for c in corners], normal))
    return points, faces


def shells(piece):
    """One welded, simplified bmesh per colour, standing in the model's resting pose in Roblox axes."""
    points, faces = read_module(piece["module"])
    spot = Matrix.Translation(piece["at"]) @ Matrix.Rotation(math.radians(piece["turn"]), 4, "Y") @ Matrix.Diagonal((*piece["scale"], 1))
    made, against = {}, 0
    for paint, corners, normal in faces:
        if paint not in made:
            made[paint] = (bmesh.new(), {})
        bm, seen = made[paint]
        for corner in corners:
            if corner not in seen:
                seen[corner] = bm.verts.new(points[corner])
        if len(set(corners)) < 3:
            continue
        try:
            face = bm.faces.new([seen[c] for c in corners])
        except ValueError:  # the same face twice
            continue
        face.normal_update()
        if normal is not None and face.normal.dot(normal) < 0:
            against += 1
            face.normal_flip()
    for bm, _ in made.values():
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0001)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0001)
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1.5), verts=bm.verts, edges=bm.edges, use_dissolve_boundaries=False)
        bmesh.ops.transform(bm, matrix=spot, verts=bm.verts)
        bmesh.ops.triangulate(bm, faces=bm.faces)
    return {paint: bm for paint, (bm, _) in made.items()}, against


def squeeze(bm, ratio):
    """Collapses edges until about `ratio` of the triangles are left."""
    mesh = bpy.data.meshes.new("squeeze")
    bm.to_mesh(mesh)
    thing = bpy.data.objects.new("squeeze", mesh)
    bpy.context.scene.collection.objects.link(thing)
    modifier = thing.modifiers.new("less", "DECIMATE")
    modifier.ratio = ratio
    done = thing.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    less = bmesh.new()
    less.from_mesh(done)
    bpy.data.objects.remove(thing)
    bpy.data.meshes.remove(mesh)
    bm.free()
    return less


def colours(data):
    found = {}
    for models in data.values():
        for model in models:
            for part in model["parts"]:
                found.setdefault(part["n"], tuple(part["c"]))
    return found


def add(near, model, palette, known, piece, bm, paint):
    color, finish = piece["paint"][paint]
    own = next((tuple(p["c"]) for p in model["parts"] if p["n"] == color), known[color])
    joint = next(i for i, j in enumerate(model["joints"]) if j["name"] == piece["joint"])
    name = "__".join(filter(None, [base.clean(piece["joint"]), base.TINTS.get(color), finish]))
    if name not in near:
        fresh = bmesh.new()
        fresh.loops.layers.uv.new("UVMap")
        near[name] = (fresh, joint)
    target = near[name][0]
    layer = target.loops.layers.uv.active
    spot = palette.uv(own)
    move = base.AXES @ Matrix.Translation(-Vector(model["joints"][joint]["at"]))
    copies = {vert: target.verts.new(move @ vert.co) for vert in bm.verts}
    for face in bm.faces:
        try:
            made = target.faces.new([copies[vert] for vert in face.verts])
        except ValueError:  # two collapsed faces that became the same one
            continue
        made.smooth = True
        for loop in made.loops:
            loop[layer].uv = spot


def picture(path, objects, model):
    """Three quarter view from the front, nearest level only."""
    scene = bpy.context.scene
    for thing in objects:
        thing.hide_render = "__L" in thing.name
    low, high = Vector(model["low"]), Vector(model["high"])
    middle = base.AXES @ ((low + high) / 2)
    reach = max((high - low).length, 4)
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.angle = math.radians(26)
    camera.location = middle + Vector((0.45, 0.9, 0.36)).normalized() * reach * 2.25
    camera.rotation_euler = (middle - camera.location).to_track_quat("-Z", "Y").to_euler()
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (math.radians(-38), math.radians(24), 0)
    for thing in (camera, sun):
        scene.collection.objects.link(thing)
    scene.camera = camera
    scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.7, 0.85, 0.88, 1)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = 560, 460
    scene.render.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--models", default=os.path.join(base.ROOT, "build", "models.json"))
    parser.add_argument("--out", default=os.path.join(base.ROOT, "art", "exports", "mesh", "kit"))
    parser.add_argument("--ids", default="")
    parser.add_argument("--picture", default="", help="folder for a before and an after picture of every model")
    options = parser.parse_args()
    with open(options.models, encoding="utf-8") as source:
        data = json.load(source)
    wanted = set(filter(None, options.ids.split(","))) or set(RECIPES)
    os.makedirs(options.out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "NONE"
    palette, known = base.Palette(data), colours(data)
    sheet = os.path.join(options.out, "palette_512.png")
    palette.write(sheet)
    looks = base.materials(sheet)
    base.test_cube(options.out, looks[""], palette)
    report, names, used, bad = [], [], set(), 0
    for key, (group, dropped, pieces) in RECIPES.items():
        if key not in wanted:
            continue
        model = next(m for m in data[group] if m["id"] == key)
        target = base.TARGET[base.class_of(group, key)]
        kept = {**model, "parts": [p for i, p in enumerate(model["parts"]) if i not in set(dropped)]}
        problems, modules = [], []
        for piece in pieces:
            made, against = shells(piece)
            used.add(piece["module"])
            modules += [(piece, paint, bm) for paint, bm in made.items()]
            if against > 0:
                problems.append(f"{piece['module']}: {against} faces turned")
        size = {id(piece): sum(len(bm.faces) for other, _, bm in modules if other is piece) for piece in pieces}
        large = sum(count for count in size.values() if count > LARGE)
        small = sum(size.values()) - large
        # Round parts stay round: modules give up small bevels before the project's own parts get coarser.
        for quality in base.QUALITY[1:5]:
            near = base.build(kept, palette, quality, 0) if kept["parts"] else {}
            own = base.triangles(near)
            if own + small + large * LEAST <= target:
                break
        if own + small + large > target:
            # Small modules are already coarse, so they are only touched when the large ones cannot give enough.
            limit = LARGE
            if large == 0 or (target - own - small) / large < 0.3:
                limit, small, large = 0, 0, small + large
            ratio = (target - own - small) / large * 0.985
            modules = [(piece, paint, squeeze(bm, ratio) if size[id(piece)] > limit and len(bm.faces) > 24 else bm) for piece, paint, bm in modules]
        for piece, paint, bm in modules:
            add(near, model, palette, known, piece, bm, paint)
            bm.free()
        middle, far = base.build(model, palette, base.LOD1, 1), base.build(model, palette, base.LOD2, 2)
        count = base.triangles(near)
        if count > target:
            problems.append("over target")
        for name, (bm, _) in near.items():
            _, flat, outside, _ = base.checks(bm)
            if outside:
                problems.append(f"{name}: uv outside the sheet")
            if flat:
                bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-9], context="FACES_ONLY")
        prefix = f"{base.file_id(group, key)}_{VERSION:02d}"
        objects = []
        for name, (bm, joint) in {**near, **middle, **far}.items():
            at = base.AXES @ Vector(model["joints"][joint]["at"])
            objects.append(base.to_object(name, bm, at, looks["neon" if "__neon" in name else "glass" if "__glass" in name else ""]))
        base.export(os.path.join(options.out, f"{prefix}_model.fbx"), objects)
        if options.picture:
            os.makedirs(options.picture, exist_ok=True)
            picture(os.path.join(options.picture, f"{key}_kit.png"), objects, model)
        base.wipe()
        if options.picture:
            before = base.build(model, palette, base.QUALITY[2], 0)
            old = [base.to_object(n, bm, base.AXES @ Vector(model["joints"][j]["at"]), looks["neon" if "__neon" in n else "glass" if "__glass" in n else ""]) for n, (bm, j) in before.items()]
            picture(os.path.join(options.picture, f"{key}_own.png"), old, model)
            base.wipe()
        names.append([f"{prefix}_model.fbx", group, key, "(all parts)"])
        report.append([key, group, prefix, target, count, base.triangles(middle), base.triangles(far), " ".join(sorted({p["module"] for p in pieces})), " ".join(sorted({**near, **middle, **far})), "; ".join(problems) or "ok"])
        bad += bool(problems)
        for bm, _ in {**near, **middle, **far}.values():
            bm.free()
    if wanted == set(RECIPES):
        for title, head, rows in (
            ("report_kit.csv", ["id", "group", "file_prefix", "target_triangles", "lod0", "lod1", "lod2", "modules", "objects", "checks"], report),
            ("names_kit.csv", ["file", "group", "id", "joint"], names),
        ):
            with open(os.path.join(options.out, title), "w", newline="", encoding="utf-8") as out:
                writer = csv.writer(out)
                writer.writerow(head)
                writer.writerows(rows)
        with open(os.path.join(PACK, "SHA256SUMS"), "w", encoding="utf-8") as out:
            for file in sorted(os.listdir(PACK)):
                if file not in ("SHA256SUMS", "README.md"):
                    with open(os.path.join(PACK, file), "rb") as body:
                        out.write(f"{hashlib.sha256(body.read()).hexdigest()}  {file}\n")
    for row in report:
        print(row[0], row[4], row[9])
    print(f"kit: {len(report)} models, {len(used)} modules, {bad} with problems")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
