"""Exports and re-imports every model group, four Blender processes at a time.

    lune run tools/build/export_models build/models.json
    python3 tools/blender/build_all.py [version]

FBX files go to art/exports/mesh/<group>. They are not kept in git because this script recreates them in under a minute.
"""
import concurrent.futures
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "art", "exports", "mesh")
GROUPS = ["producers", "products", "decor", "landmarks", "weapons", "bodies", "kit"]
VERSION = sys.argv[1] if len(sys.argv) > 1 else "1"


def work(group):
    folder = os.path.abspath(os.path.join(OUT, group))
    lines = []
    build = ["build_kit.py"] if group == "kit" else ["build_meshes.py", "--group", group, "--version", VERSION]
    for script, *extra in ([*build, "--out", folder], ["check_meshes.py", "--group", group, "--dir", folder]):
        done = subprocess.run([sys.executable, os.path.join(HERE, script), *extra], capture_output=True, text=True)
        text = done.stdout + done.stderr
        lines += [line for line in text.splitlines() if line.startswith(group + ":") or "differs" in line or "rror" in line or "missing" in line]
        if done.returncode:
            return False, lines
    return True, lines


with concurrent.futures.ThreadPoolExecutor(4) as pool:
    results = list(pool.map(work, GROUPS))
for ok, lines in results:
    print("\n".join(lines))
sys.exit(0 if all(ok for ok, _ in results) else 1)
