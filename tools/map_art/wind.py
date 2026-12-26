"""Marks what the wind moves on the level map's painting: flowers, wheat, crops and the crowns of trees, for the wind shader.

    python tools/map_art/wind.py            # assets/map/wind.png
    python tools/map_art/wind.py --check    # also captures/new/wind_check.png: what moves, on the painting

The shader bends the painting itself, so nothing new has to be painted. wind.png has half as many pixels as the map:

- red: how far things bend in a gust. Flowers and wheat bend far, crowns little.
- green: how much small leaves flutter.
- blue: how much the light plays on it as a gust passes, on wheat and grass.

Everything fades out toward its edge, where the picture would tear otherwise. Colors tell the petals, the wheat and the
grass apart. Where to look for them is below, in pixels of the map; another painting needs these places again.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets/map"
WIDTH, HEIGHT = 1935, 1290  # the map
SMALLER = 2  # pixels of the map for a pixel of wind.png

# Where flowers stand: middle and radius.
FLOWERS = [
    (103, 862, 26), (206, 875, 22), (217, 862, 18), (38, 976, 26), (881, 982, 24), (541, 1002, 20), (1124, 1024, 24), (12, 1057, 22), (824, 1083, 26),
    (828, 1142, 24), (1083, 1158, 22), (1168, 1172, 26), (494, 1188, 24), (118, 1208, 48), (889, 1206, 26), (1394, 1214, 32), (1072, 1214, 28),
    (559, 1216, 22), (945, 1231, 16), (107, 1254, 32), (971, 1258, 14), (517, 1266, 26), (522, 901, 15), (636, 902, 14),
]
WHEAT = [(418, 745), (470, 715), (560, 660), (640, 648), (735, 650), (735, 700), (668, 740), (590, 684), (500, 760), (492, 826), (418, 826)]
CROPS = [(335, 1090), (385, 1052), (500, 1043), (590, 1047), (608, 1062), (585, 1102), (510, 1148), (420, 1155), (355, 1122)]
# The plants in the flower boxes of the cheese shop: middle, half the width and half the height.
BOXES = [(262, 874, 19, 6), (321, 874, 18, 6)]
# Crowns of the leafy trees and bushes: middle, half the width and half the height.
CROWNS = [
    (98, 953, 35, 31), (159, 1003, 32, 27), (153, 1074, 42, 39), (239, 1079, 42, 41), (205, 1188, 33, 32), (271, 1193, 45, 42), (631, 1115, 28, 28),
    (663, 1034, 33, 31), (780, 1203, 43, 42), (943, 1039, 41, 39), (1012, 1078, 34, 31), (925, 1119, 30, 28), (1142, 1101, 32, 29), (1235, 1045, 40, 37),
    (1271, 1184, 42, 40), (1417, 1055, 36, 34), (1749, 949, 43, 39), (1686, 1102, 40, 36), (1754, 1076, 29, 27), (131, 771, 24, 20),
]
# What stands in front of the wheat and has to stay straight.
SOLID = [[(488, 830), (497, 768), (590, 684), (672, 742), (672, 830)], [(664, 700), (740, 700), (740, 870), (664, 870)], [(330, 700), (420, 716), (430, 790), (410, 830), (330, 830)], [(410, 818), (495, 818), (495, 860), (410, 860)]]


def area(outlines: list[list[tuple[float, float]]]) -> np.ndarray:
    mask = Image.new("L", (WIDTH, HEIGHT))
    for outline in outlines:
        ImageDraw.Draw(mask).polygon(outline, fill=1)
    return np.asarray(mask) > 0


def soften(mask: np.ndarray, grow: float, fade: float) -> np.ndarray:
    """1 up to `grow` pixels around the mask, then down to 0 within `fade` pixels."""
    away = ndimage.distance_transform_edt(~mask)
    x = np.clip(1.0 - (away - grow) / fade, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)


def find(picture: np.ndarray) -> np.ndarray:
    red, green, blue = np.moveaxis(picture, 2, 0)
    light = picture.max(axis=2)
    down, right = np.mgrid[0:HEIGHT, 0:WIDTH]

    near = np.zeros((HEIGHT, WIDTH), bool)
    for x, y, radius in FLOWERS:
        near |= (right - x) ** 2 + (down - y) ** 2 < radius ** 2
    colorful = (light > 180) | (light - picture.min(axis=2) > 70)  # path stones are neither
    petals = near & colorful & (red >= green - 6) & (light > 140) & (light > ndimage.gaussian_filter(light, 14) + 18)
    flowers = soften(petals, 2.0, 6.0)

    # The wheat fades toward the buildings, and may wave over the grass behind it.
    golden = ndimage.binary_opening(ndimage.binary_closing(area([WHEAT]) & (red > green + 8) & (green > blue + 25), iterations=3), iterations=2) & ~area(SOLID)
    free = np.clip((ndimage.distance_transform_edt(~area(SOLID)) - 1.0) / 14.0, 0.0, 1.0)
    wheat = soften(golden, 1.0, 5.0) * free

    crops = soften(area([CROPS]) & (green > red - 4), 1.0, 4.0)

    def ovals(places: list[tuple[float, float, float, float]]) -> np.ndarray:
        inside = np.zeros((HEIGHT, WIDTH))
        for x, y, wide, high in places:
            away = np.hypot((right - x) / wide, (down - y) / high)
            inside = np.maximum(inside, np.clip((1.22 - away) / 0.24, 0.0, 1.0))
        return inside
    crowns, boxes = ovals(CROWNS), ovals(BOXES)

    grass = ndimage.gaussian_filter(((green > red + 6) & (green > blue + 40) & (light > 70)).astype(float), 3.0) * (1.0 - crowns)

    bend = np.maximum.reduce([flowers, wheat * 0.95, crops * 0.5, boxes * 0.4, crowns * 0.42])
    flutter = np.maximum.reduce([crowns, flowers * 0.35, boxes * 0.5, crops * 0.3])
    shine = np.maximum(wheat, grass * 0.45)
    return np.dstack([bend, flutter, shine])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true")
    ground = Image.open(ASSETS / "map_ground.jpg").convert("RGB").resize((WIDTH, HEIGHT), Image.LANCZOS)
    wind = find(np.asarray(ground).astype(float))
    small = Image.fromarray((wind * 255).round().astype(np.uint8)).resize((round(WIDTH / SMALLER), HEIGHT // SMALLER), Image.BOX)
    small.save(ASSETS / "wind.png", optimize=True)
    print(ASSETS / "wind.png", small.size, "moves: %.1f%% of the map" % (100 * (wind[..., 0] > 0.05).mean()))
    if parser.parse_args().check:
        marked = np.asarray(ground) * (0.45 + 0.0 * wind) + np.dstack([wind[..., 0] * 200, wind[..., 2] * 60, wind[..., 1] * 160])
        Image.fromarray(marked.clip(0, 255).astype(np.uint8)).save(ROOT / "captures/new/wind_check.png")
