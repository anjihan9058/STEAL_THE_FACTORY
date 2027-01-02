"""Turns the project's own procedural models into low-poly FBX files that Roblox Studio can import.

    lune run tools/build/export_models build/models.json
    python3 tools/blender/build_meshes.py --group producers --ids F57,F60
    blender -b -P tools/blender/build_meshes.py -- --group producers        (same thing inside Blender)

Works with Blender 4.1 or newer, or with the "bpy" package from PyPI. Needs no add-ons and no network.

What comes out (default folder art/exports/mesh):
    F057_01_body.fbx        one file per moving part: ID, version, part name
    F057_01_model.fbx       the whole model in one file, the one meant for the Studio importer
    TEST_cube_4stud.fbx     scale check, must be exactly 4 x 4 x 4 studs after import
    palette_512.png         one shared 512 px colour sheet, no other textures
    report_<group>.csv      triangles per LOD, target, pivot, UV and normal checks for every file
    names_<group>.csv       file name to catalogue id table

Object names inside a file tell the game what a mesh is:  part[__seat|__a|__b][__neon|__glass][__L1|__L2]
"""
import argparse
import csv
import json
import math
import os
import re
import struct
import sys
import time
import zlib

import bpy  # first: the PyPI package makes bmesh and mathutils available
import bmesh
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

# Internal triangle targets from the art direction. These are not Roblox limits.
TARGET = {"simple": 500, "regular": 2500, "flagship": 7000, "boss": 12000}
FLAGSHIP = {"F43", "F57", "F58", "F60", "Hub01"}
BOSS = {"Boss01"}
SIMPLE_GROUPS = {"products"}
# Ball columns, ball rows, cylinder sides, rounded box edges. The finest one that fits the target is used.
QUALITY = [(18, 12, 20, True), (16, 10, 16, True), (12, 8, 12, True), (12, 8, 12, False), (10, 6, 10, False), (8, 5, 8, False), (6, 4, 6, False)]
LOD1 = (8, 5, 8, False)
LOD2 = (6, 4, 6, False)
TINTS = {"seat": "seat", "a": "a", "b": "b", "env:a": "a", "env:b": "b"}
GROUP_MARK = {"producers": "", "bodies": "B", "products": "P", "weapons": "", "landmarks": "", "decor": ""}
SHEET, CELLS = 512, 16

# Roblox is Y up, Blender is Z up.
AXES = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def class_of(group, name):
    if name in BOSS:
        return "boss"
    if name in FLAGSHIP and group != "products":
        return "flagship"
    return "simple" if group in SIMPLE_GROUPS else "regular"


def file_id(group, name):
    match = re.fullmatch(r"([FWX])(\d+)", name)
    return (f"{match[1]}{int(match[2]):03d}" if match else name) + GROUP_MARK[group]


def clean(name):
    return re.sub(r"[^A-Za-z0-9]", "_", name.replace("-", "m"))


class Palette:
    """One flat swatch per colour. UVs point at swatch centres, so no seams and no bleeding."""

    def __init__(self, data):
        colors = sorted({tuple(p["c"]) for group in data.values() for model in group for p in model["parts"]})
        if len(colors) > CELLS * CELLS:
            raise SystemExit(f"{len(colors)} colours do not fit on one sheet")
        self.slot = {color: index for index, color in enumerate(colors)}

    def uv(self, color):
        index = self.slot[tuple(color)]
        return ((index % CELLS + 0.5) / CELLS, 1 - (index // CELLS + 0.5) / CELLS)

    def write(self, path):
        step = SHEET // CELLS
        order = {index: color for color, index in self.slot.items()}
        rows = bytearray()
        for y in range(SHEET):
            rows.append(0)
            for x in range(SHEET):
                rows.extend(order.get(y // step * CELLS + x // step, (230, 241, 232)))

        def chunk(kind, body):
            return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))

        with open(path, "wb") as out:
            out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SHEET, SHEET, 8, 2, 0, 0, 0)))
            out.write(chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))


def primitive(part, quality):
    columns, rows, sides, rounded = quality
    bm = bmesh.new()
    size = part["z"]
    shape = part["s"]
    if shape == "box":
        bmesh.ops.create_cube(bm, size=1)
    elif shape == "ball":
        bmesh.ops.create_uvsphere(bm, u_segments=columns, v_segments=rows, radius=0.5)
    elif shape == "cyl":
        bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=0.5, radius2=0.5, depth=1, matrix=Matrix.Rotation(math.pi / 2, 4, "Y"))
    else:
        corners = [(-0.5, -0.5, -0.5), (0.5, -0.5, -0.5), (-0.5, -0.5, 0.5), (0.5, -0.5, 0.5), (-0.5, 0.5, 0.5), (0.5, 0.5, 0.5)]
        verts = [bm.verts.new(c) for c in corners]
        for face in ((0, 1, 3, 2), (2, 3, 5, 4), (0, 4, 5, 1), (0, 2, 4), (1, 5, 3)):
            bm.faces.new([verts[i] for i in face])
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if shape == "box" and rounded and min(size) > 0.12:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(size) * 0.16, segments=1, profile=0.5, affect="EDGES")
    return bm


def place(part, pivot):
    q = part["m"]
    world = Matrix(((q[3], q[4], q[5], q[0]), (q[6], q[7], q[8], q[1]), (q[9], q[10], q[11], q[2]), (0, 0, 0, 1)))
    return AXES @ Matrix.Translation(-Vector(pivot)) @ world


def finish_of(part):
    if part["t"] == "neon":
        return "neon"
    return "glass" if part["t"] == "glass" or part["a"] > 0 else ""


def materials(path):
    found = {}
    for name in ("", "neon", "glass"):
        title = "STF_Palette" + (f"_{name}" if name else "")
        material = bpy.data.materials.new(title)
        material.use_nodes = True
        tree = material.node_tree
        shader = next(node for node in tree.nodes if node.type == "BSDF_PRINCIPLED")
        image = tree.nodes.new("ShaderNodeTexImage")
        image.image = bpy.data.images.load(path, check_existing=True)
        image.interpolation = "Closest"
        tree.links.new(image.outputs["Color"], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = 0.75
        found[name] = material
    return found


def build(model, palette, quality, level):
    """Returns {object name: (bmesh, joint index)}. Every shell is welded, closed and faces outwards."""
    biggest = max(max(p["z"]) for p in model["parts"])
    layers = {}
    for part in model["parts"]:
        if level == 2 and (part["d"] or max(part["z"]) < biggest * 0.12):
            continue
        if level == 1 and part["d"]:
            continue
        joint = model["joints"][part["j"] - 1]
        name = clean(joint["name"])
        tint = TINTS.get(part["n"])
        for extra in (tint, finish_of(part), f"L{level}" if level else ""):
            if extra:
                name += "__" + extra
        if name not in layers:
            target = bmesh.new()
            target.loops.layers.uv.new("UVMap")
            layers[name] = (target, part["j"] - 1)
        target = layers[name][0]
        shell = primitive(part, quality)
        bmesh.ops.transform(shell, matrix=place(part, joint["at"]), verts=shell.verts)
        bmesh.ops.remove_doubles(shell, verts=shell.verts, dist=0.0005)
        bmesh.ops.recalc_face_normals(shell, faces=shell.faces)
        if shell.calc_volume(signed=True) < 0:
            bmesh.ops.reverse_faces(shell, faces=shell.faces)
        bmesh.ops.triangulate(shell, faces=shell.faces)
        layer = target.loops.layers.uv.active
        spot = palette.uv(part["c"])
        copies = {vert: target.verts.new(vert.co) for vert in shell.verts}
        for face in shell.faces:
            made = target.faces.new([copies[vert] for vert in face.verts])
            made.smooth = True
            for loop in made.loops:
                loop[layer].uv = spot
        shell.free()
    return layers


def triangles(layers):
    return sum(len(bm.faces) for bm, _ in layers.values())


def checks(bm):
    bm.verts.ensure_lookup_table()
    bm.edges.ensure_lookup_table()
    layer = bm.loops.layers.uv.active
    open_edges = sum(1 for edge in bm.edges if not edge.is_manifold)
    flat = sum(1 for face in bm.faces if face.calc_area() < 1e-9)
    outside = sum(1 for face in bm.faces for loop in face.loops if not (0 <= loop[layer].uv.x <= 1 and 0 <= loop[layer].uv.y <= 1))
    return open_edges, flat, outside, bm.calc_volume(signed=True) > 0


def to_object(name, bm, location, material):
    mesh = bpy.data.meshes.new(name)
    for edge in bm.edges:
        # Creases stay crisp, round bodies stay round.
        edge.smooth = len(edge.link_faces) != 2 or edge.calc_face_angle(0) < math.radians(38)
    bm.to_mesh(mesh)
    mesh.materials.append(material)
    thing = bpy.data.objects.new(name, mesh)
    thing.location = location
    bpy.context.scene.collection.objects.link(thing)
    return thing


def export(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for thing in objects:
        thing.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
        object_types={"MESH", "EMPTY"},
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        axis_forward="-Z",
        axis_up="Y",
        bake_space_transform=True,
        use_mesh_modifiers=False,
        mesh_smooth_type="OFF",
        add_leaf_bones=False,
        bake_anim=False,
        path_mode="STRIP",
    )


def wipe():
    for thing in list(bpy.data.objects):
        bpy.data.objects.remove(thing)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh)


def test_cube(folder, material, palette):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=4)
    layer = bm.loops.layers.uv.new("UVMap")
    for face in bm.faces:
        for loop in face.loops:
            loop[layer].uv = palette.uv(next(iter(palette.slot)))
    bmesh.ops.triangulate(bm, faces=bm.faces)
    export(os.path.join(folder, "TEST_cube_4stud.fbx"), [to_object("TEST_cube_4stud", bm, (0, 0, 2), material)])
    bm.free()
    wipe()


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    parser = argparse.ArgumentParser()
    parser.add_argument("--models", default=os.path.join(ROOT, "build", "models.json"))
    parser.add_argument("--out", default=os.path.join(ROOT, "art", "exports", "mesh"))
    parser.add_argument("--group", default="producers", choices=sorted(GROUP_MARK))
    parser.add_argument("--ids", default="")
    parser.add_argument("--version", type=int, default=1)
    parser.add_argument("--whole-only", action="store_true", help="skip the one-file-per-part exports")
    parser.add_argument("--report-only", action="store_true", help="only count and check, write no FBX")
    parser.add_argument("--blend", default="", help="also save the scene of the last model to this .blend file")
    options = parser.parse_args(argv)
    with open(options.models, encoding="utf-8") as source:
        data = json.load(source)
    os.makedirs(options.out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "NONE"
    palette = Palette(data)
    sheet = os.path.join(options.out, "palette_512.png")
    palette.write(sheet)
    looks = materials(sheet)
    if not options.report_only:
        test_cube(options.out, looks[""], palette)
    wanted = set(filter(None, options.ids.split(",")))
    unknown = wanted - {model["id"] for model in data[options.group]}
    if unknown:
        raise SystemExit("unknown ids: " + ", ".join(sorted(unknown)))
    started = time.time()
    report, names, bad = [], [], 0
    for model in data[options.group]:
        if wanted and model["id"] not in wanted:
            continue
        kind = class_of(options.group, model["id"])
        target = TARGET[kind]
        for quality in QUALITY:
            near = build(model, palette, quality, 0)
            if triangles(near) <= target:
                break
            if quality is not QUALITY[-1]:
                for bm, _ in near.values():
                    bm.free()
        middle, far = build(model, palette, LOD1, 1), build(model, palette, LOD2, 2)
        problems = []
        joint_names = [joint["name"] for joint in model["joints"]]
        if len({clean(name) for name in joint_names}) != len(joint_names):
            problems.append("part names clash")
        if any(joint["parent"] > index for index, joint in enumerate(model["joints"])):
            problems.append("parent after child")
        lowest = min(v.co.z + model["joints"][joint]["at"][1] for bm, joint in near.values() for v in bm.verts)
        for name, (bm, _) in {**near, **middle, **far}.items():
            open_edges, flat, outside, outward = checks(bm)
            if open_edges:
                problems.append(f"{name}: {open_edges} open edges")
            if flat:
                problems.append(f"{name}: {flat} empty faces")
            if outside:
                problems.append(f"{name}: uv outside the sheet")
            if not outward:
                problems.append(f"{name}: inside out")
        count = triangles(near)
        if count > target:
            problems.append("over target")
        prefix = f"{file_id(options.group, model['id'])}_{options.version:02d}"
        if not options.report_only:
            objects, per_joint = [], {}
            for name, (bm, joint) in {**near, **middle, **far}.items():
                at = AXES @ Vector(model["joints"][joint]["at"])
                thing = to_object(name, bm, at, looks["neon" if "__neon" in name else "glass" if "__glass" in name else ""])
                objects.append(thing)
                per_joint.setdefault(joint, []).append(thing)
            export(os.path.join(options.out, f"{prefix}_model.fbx"), objects)
            if options.blend:
                bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(options.blend), compress=True)
            if not options.whole_only:
                for joint, things in per_joint.items():
                    for thing in things:
                        thing.location = (0, 0, 0)  # the joint is the origin of its own file
                    export(os.path.join(options.out, f"{prefix}_{clean(joint_names[joint])}.fbx"), things)
            wipe()
        names.append([f"{prefix}_model.fbx", options.group, model["id"], "(all parts)"])
        for name in joint_names:
            names.append([f"{prefix}_{clean(name)}.fbx", options.group, model["id"], name])
        size = [round(model["high"][i] - model["low"][i], 2) for i in range(3)]
        report.append([model["id"], prefix, kind, target, count, triangles(middle), triangles(far), len(near), len(joint_names), *size, round(lowest, 3), "; ".join(problems) or "ok"])
        bad += bool(problems)
        for bm, _ in {**near, **middle, **far}.values():
            bm.free()
    tag = options.group if not wanted else f"{options.group}_partial"
    with open(os.path.join(options.out, f"report_{tag}.csv"), "w", newline="", encoding="utf-8") as out:
        writer = csv.writer(out)
        writer.writerow(["id", "file_prefix", "class", "target_triangles", "lod0", "lod1", "lod2", "lod0_meshes", "joints", "size_x", "size_y", "size_z", "lowest_point_y", "checks"])
        writer.writerows(report)
    with open(os.path.join(options.out, f"names_{tag}.csv"), "w", newline="", encoding="utf-8") as out:
        writer = csv.writer(out)
        writer.writerow(["file", "group", "id", "joint"])
        writer.writerows(names)
    print(f"{options.group}: {len(report)} models, {bad} with problems, {time.time() - started:.1f} s")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
