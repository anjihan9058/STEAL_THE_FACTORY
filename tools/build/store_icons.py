"""Draws the eight product icons and the experience icon from the game's own models (512 x 512 PNG).

    lune run tools/build/export_models build/models.json
    THREE_DIR=/path/with/node_modules python3 tools/build/store_icons.py

Needs Pillow, Node with Playwright and three.js. Roblox shows product icons in a circle, so everything stays inside it.
"""
import concurrent.futures
import math
import os
import random
import subprocess

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = "art/exports/store"
PLAIN = (214, 235, 234)
ICONS = {
    # name: (model group, model id, yaw, pitch, background, extra)
    "P01_rails": ("landmarks", "Rail01", 40, 34, "#BA91FF", "bubbles"),
    "P02_docks": ("decor", "dock_ship", 32, 24, "#86D8C2", ""),
    "P03_victory": ("bodies", "F57", 40, 10, "#FFD36A", "confetti"),
    "P04_warehouse": ("landmarks", "Shed01", 30, 14, "#86D8C2", ""),
    "P05_observatory": ("decor", "env_observatory", 24, 12, "#36516A", "stars"),
    "P06_foundry": ("landmarks", "Hub01", 32, 12, "#FF983B", ""),
    "D01_skyshow": ("landmarks", "Hub01", 32, 12, "#17283B", "fireworks"),
    "D02_parade": ("producers", "F43", 30, 10, "#68E9FF", "confetti"),
    "experience": ("bodies", "F57", 28, 4, "#68E9FF", "stars"),
}


def render(name):
    group, model, yaw, pitch, _, _ = ICONS[name]
    path = f"build/icons/{name}.png"
    env = {**os.environ, "LABELS": "0", "CELL": "1024", "COLUMNS_PER_SHEET": "1", "REACH": "2.5", "YAW": str(yaw), "PITCH": str(pitch)}
    subprocess.run(["node", "tools/build/render_models.mjs", group, path, model], env=env, check=True, capture_output=True)
    return path


def compose(name, path):
    _, _, _, _, color, extra = ICONS[name]
    shot = Image.open(path).convert("RGB")
    plain = Image.new("RGB", shot.size, shot.getpixel((2, 2)))
    mask = ImageChops.difference(shot, plain).convert("L").point(lambda v: 255 if v > 6 else 0).filter(ImageFilter.MedianFilter(3))
    box = mask.getbbox()
    shot, mask = shot.crop(box), mask.crop(box)
    size = 1024
    art = Image.new("RGB", (size, size), color)
    draw = ImageDraw.Draw(art)
    light = Image.new("L", (size, size), 0)
    ImageDraw.Draw(light).ellipse((120, 60, 904, 844), fill=90)
    art.paste(Image.new("RGB", (size, size), "#FFFFFF"), mask=light.filter(ImageFilter.GaussianBlur(120)))
    rng = random.Random(name)
    tints = ["#FF983B", "#FFD36A", "#68E9FF", "#BA91FF", "#FFFFFF", "#FF566F"]

    def spot(reach):
        angle, far = rng.uniform(0, math.tau), size * rng.uniform(0.3, reach)
        return size / 2 + math.cos(angle) * far, size / 2 + math.sin(angle) * far

    if extra in ("stars", "fireworks"):
        for _ in range(40):
            x, y = spot(0.49)
            r = rng.uniform(3, 9)
            draw.ellipse((x - r, y - r, x + r, y + r), fill=rng.choice(["#FFD36A", "#FFFFFF"]))
    if extra == "fireworks":
        for cx, cy, reach in ((300, 360, 230), (730, 330, 200), (512, 190, 130)):
            tint = rng.choice(tints[:4])
            for ray in range(14):
                a = ray / 14 * math.tau
                draw.line((cx + math.cos(a) * reach * 0.35, cy + math.sin(a) * reach * 0.35, cx + math.cos(a) * reach, cy + math.sin(a) * reach), fill=tint, width=12)
    if extra == "confetti":
        for _ in range(46):
            x, y = spot(0.48)
            r = rng.uniform(8, 18)
            turn = rng.uniform(0, math.pi)
            draw.polygon([(x + math.cos(turn + k * math.pi / 2) * r, y + math.sin(turn + k * math.pi / 2) * r * 0.6) for k in range(4)], fill=rng.choice(tints))
    if extra == "bubbles":
        for _ in range(16):
            x, y = spot(0.46)
            r = rng.uniform(14, 46)
            draw.ellipse((x - r, y - r, x + r, y + r), outline="#FFFFFF", width=7)
    # The whole subject fits inside the circle that Roblox cuts out.
    fill, drop = {"D01_skyshow": (0.5, 250), "experience": (1.12, 20)}.get(name, (0.9, 0))
    scale = size * fill / math.hypot(*shot.size)
    target = (round(shot.width * scale), round(shot.height * scale))
    art.paste(shot.resize(target, Image.LANCZOS), ((size - target[0]) // 2, (size - target[1]) // 2 + drop), mask.resize(target, Image.LANCZOS))
    art.resize((512, 512), Image.LANCZOS).save(f"{OUT}/{name}.png", optimize=True)


os.makedirs(OUT, exist_ok=True)
os.makedirs("build/icons", exist_ok=True)
with concurrent.futures.ThreadPoolExecutor(3) as pool:
    for name, path in zip(ICONS, pool.map(render, ICONS)):
        compose(name, path)
print(len(ICONS), "icons in", OUT)
