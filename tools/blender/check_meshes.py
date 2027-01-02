"""Imports the exported FBX files again and compares them with the source numbers.

    python3 tools/blender/check_meshes.py --group producers [--picture build/fbx.png --ids F57,F43]
"""
import argparse
import csv
import json
import math
import os
import sys

import bpy
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path, axis_forward="-Z", axis_up="Y")
    bpy.context.view_layer.update()
    return [thing for thing in bpy.data.objects if thing.type == "MESH"]


def box(things):
    low, high = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for thing in things:
        for vert in thing.data.vertices:
            at = thing.matrix_world @ vert.co
            at = Vector((at.x, at.z, -at.y))  # back to Roblox axes
            low, high = Vector(map(min, low, at)), Vector(map(max, high, at))
    return low, high


def picture(path, out):
    things = load(path)
    for thing in things:
        thing.hide_render = "__L" in thing.name
    low, high = box([thing for thing in things if not thing.hide_render])
    middle = (low + high) / 2
    middle = Vector((middle.x, -middle.z, middle.y))
    reach = (high - low).length
    scene = bpy.context.scene
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.angle = math.radians(26)
    camera.location = middle + Vector((0.5, 0.8, 0.38)).normalized() * reach * 2.3
    camera.rotation_euler = (middle - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(camera)
    scene.camera = camera
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (math.radians(-35), math.radians(20), 0)
    scene.collection.objects.link(sun)
    scene.world = bpy.data.worlds.new("World")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.7, 0.85, 0.88, 1)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 16
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x = scene.render.resolution_y = 420
    scene.render.filepath = os.path.abspath(out)
    bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--models", default=os.path.join(ROOT, "build", "models.json"))
    parser.add_argument("--dir", default=os.path.join(ROOT, "art", "exports", "mesh"))
    parser.add_argument("--group", default="producers")
    parser.add_argument("--ids", default="")
    parser.add_argument("--picture", default="", help="folder for one picture per model")
    options = parser.parse_args()
    with open(options.models, encoding="utf-8") as source:
        data = json.load(source)
    wanted = set(filter(None, options.ids.split(",")))
    low, high = box(load(os.path.join(options.dir, "TEST_cube_4stud.fbx")))
    size = high - low
    if max(abs(size[i] - 4) for i in range(3)) > 0.001 or abs(low.y) > 0.001:
        raise SystemExit(f"test cube came back as {tuple(size)}, lowest point {low.y}")
    table = f"names_{options.group}{'_partial' if wanted else ''}.csv"
    with open(os.path.join(options.dir, table), newline="", encoding="utf-8") as source:
        whole = {row["id"]: row["file"] for row in csv.DictReader(source) if row["joint"] == "(all parts)"}
    # The kit replaces some models of two groups.
    models = data[options.group] if options.group in data else [model for group in ("landmarks", "decor") for model in data[group] if model["id"] in whole]
    bad = checked = 0
    for model in models:
        if wanted and model["id"] not in wanted:
            continue
        path = os.path.join(options.dir, whole.get(model["id"], "-"))
        if not os.path.exists(path):
            print("missing", model["id"])
            bad += 1
            continue
        things = [thing for thing in load(path) if "__L" not in thing.name]
        low, high = box(things)
        # A tilted round part has a slightly smaller outline than its box, so allow a small difference.
        off = max(max(abs(low[i] - model["low"][i]), abs(high[i] - model["high"][i])) for i in range(3))
        room = 0.05 + 0.16 * max(model["high"][i] - model["low"][i] for i in range(3))
        checked += 1
        if off > room:
            print(model["id"], "outline differs by", round(off, 3), tuple(low), model["low"], tuple(high), model["high"])
            bad += 1
        if options.picture:
            os.makedirs(options.picture, exist_ok=True)
            picture(path, os.path.join(options.picture, model["id"] + ".png"))
    print(f"{options.group}: {checked} files imported again, {bad} differ, test cube 4 x 4 x 4")
    sys.exit(1 if bad else 0)


main()
