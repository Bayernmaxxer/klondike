"""Zeichnet die Papierkarte der Region aus den Landschaftsdaten.

Aufruf: python make_map.py <datenordner> <stadt.json,weitere.json> <ziel.jpg> [sea_ice]   (braucht numpy, scipy, pillow)
"""
import json
import sys
import zlib

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, zoom

DATA, TOWN, OUT = sys.argv[1:4]
SIDE, PLAY, SIZE = 1025, 1000.0, 1000


def read(name):
    raw = open(f"{DATA}/{name}", "rb").read()
    return zlib.decompress(raw, 47)


def cut(a):
    """Ausschnitt des begehbaren Gebiets (2 m Raster) in Kartengröße."""
    return zoom(a[12:-12, 12:-12], SIZE / (SIDE - 24), order=1)[:SIZE, :SIZE]


height = cut(np.frombuffer(read("height.z"), "<f4").reshape(SIDE, SIDE).astype(float))
relief = np.frombuffer(read("relief.z"), "u1").reshape(SIDE, SIDE, 4)
water = cut(relief[..., 3].astype(float))
trees = np.frombuffer(read("trees.z"), "<f4").reshape(-1, 6)
rng = np.random.default_rng(1897)
size = SIZE
paper = 1 + 0.05 * gaussian_filter(rng.standard_normal((size, size)), 1) + 0.6 * gaussian_filter(rng.standard_normal((size, size)), 25)
image = np.array([0.87, 0.80, 0.64]) * paper[..., None]
smooth = gaussian_filter(height, 3)
gz, gx = np.gradient(smooth)
shade = np.clip((gx + gz) * 0.55, -1, 1)
image *= (1 - 0.30 * np.clip(shade, 0, 1) + 0.10 * np.clip(-shade, 0, 1))[..., None]
ink = np.array([0.42, 0.29, 0.17])
steep = np.hypot(gx, gz)
for step, width, strength in ((10, 0.55, 0.30), (50, 0.95, 0.60)):
    distance = np.abs((smooth / step + 0.5) % 1 - 0.5) * step / np.maximum(steep, 0.05)
    line = np.clip(width + 0.5 - distance, 0, 1) * strength
    image = image * (1 - line[..., None]) + ink * line[..., None]
if "sea_ice" in sys.argv:
    # Zugefrorenes Meer: kühler Ton, Küstenlinie, darauf die Schollen der Pressrücken
    ice = np.clip(gaussian_filter((cut(relief[..., 2].astype(float)) > 128).astype(float), 0.8), 0, 1)[..., None]
    image = image * (1 - ice) + np.array([0.79, 0.81, 0.77]) * paper[..., None] * ice
    coast = np.clip(1 - np.abs(ice - 0.5) * 2.6, 0, 1)
    image = image * (1 - 0.8 * coast) + np.array([0.30, 0.24, 0.18]) * 0.8 * coast
wet = np.clip(gaussian_filter((water > 6).astype(float), 1.0) * 1.3, 0, 1)[..., None]
image = image * (1 - wet) + np.array([0.52, 0.64, 0.66]) * wet
bank = np.clip(1 - np.abs(wet - 0.5) * 3, 0, 1)
image = image * (1 - 0.7 * bank) + np.array([0.16, 0.24, 0.30]) * 0.7 * bank
canvas = Image.fromarray((np.clip(image, 0, 1) * 255).astype("u1"))
draw = ImageDraw.Draw(canvas)


def spot(x, z):
    return (x / PLAY + 1) * size / 2, (z / PLAY + 1) * size / 2


for x, z, big, turn, *_rest in json.load(open(f"{DATA}/region.json")).get("ice", []):
    px, pz = spot(x, z)
    dx, dz = np.cos(turn) * 3.2, np.sin(turn) * 3.2
    draw.line((px - dx, pz - dz, px + dx, pz + dz), fill=(104, 122, 132), width=1)
used = np.zeros((size // 17 + 2, size // 14 + 2), bool)
for x, _, z, *_rest in trees:
    if max(abs(x), abs(z)) > PLAY - 12:
        continue
    px, pz = spot(x, z)
    cell = int(pz // 17), int(px // 14)
    if used[cell]:
        continue
    used[cell] = True
    draw.polygon([(px - 3, pz + 3), (px, pz - 5), (px + 3, pz + 3)], outline=(96, 92, 60), fill=(158, 158, 112))
for town in TOWN.split(","):
    plan = json.load(open(town))
    for house in plan["buildings"]:
        m = plan["models"][house["model"]]
        out = plan.get("street_half", 8) + m["porch"] + m["half_z"]
        x = house["x"] if "x" in house else plan["street_x"] + (out if house["side"] == "east" else -out)
        z = house["z"] if "z" in house else plan["street_z"] + {"north": -out, "south": out}.get(house["side"], 0)
        px, pz = spot(x, z)
        if m.get("bare"):
            draw.line((px, pz - 8, px, pz + 8), fill=(48, 28, 18), width=3)
            continue
        draw.rectangle((px - 2.6, pz - 2.8, px + 2.6, pz + 2.8), fill=(96, 48, 32), outline=(48, 28, 18))
draw.rectangle((2, 2, size - 3, size - 3), outline=(78, 54, 32), width=2)
draw.rectangle((8, 8, size - 9, size - 9), outline=(78, 54, 32), width=1)
canvas.save(OUT, quality=86)
