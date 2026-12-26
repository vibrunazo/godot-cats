"""Cuts what the wind moves out of the level map's painting: trees, wheat, crops and flowers, for the wind shader.

    python tools/map_art/wind.py            # assets/map/wind_cut.png and wind_moves.png
    python tools/map_art/wind.py --check    # also captures/new/wind_check.png: the cutouts on pink, and the ground behind them

Only the cutouts move, over a ground that stands still: the user noticed at once when the grass around a tree was bent
along with it. The colors decide what belongs to a tree or to the wheat, compared with what is around it.

- wind_cut.png, as large as the map: what is cut out (alpha), and the ground behind its edges (color). The ground is
  the grass right beside the edge, mirrored into it. Only a few pixels of it ever show.
- wind_moves.png, half as large: how far things bend (red), how much small leaves flutter (green), how much light a gust
  brings (blue), and where in its swing a tree is (alpha, 0 for everything that waves like a field). These go on beyond
  the edges, so a leaf keeps its movement where it leaves its place.

Where to look is below, in pixels of the map; another painting needs these places again.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets/map"
WIDTH, HEIGHT = 1935, 1290  # the map
FINER = 1.6  # pixels of the painting for a pixel of the map
REACH = 14  # how far beyond an edge things may move, in pixels of the map

# Where flowers stand: middle and radius.
FLOWERS = [
    (103, 862, 26), (206, 875, 22), (217, 862, 18), (38, 976, 26), (881, 982, 24), (541, 1002, 20), (1124, 1024, 24), (12, 1057, 22), (824, 1083, 26),
    (828, 1142, 24), (1083, 1158, 22), (1168, 1172, 26), (494, 1188, 24), (118, 1208, 48), (889, 1206, 26), (1394, 1214, 32), (1072, 1214, 28),
    (559, 1216, 22), (945, 1231, 16), (107, 1254, 32), (971, 1258, 14), (517, 1266, 26), (522, 901, 15), (636, 902, 14),
]
WHEAT = [(412, 748), (470, 710), (560, 655), (640, 642), (742, 646), (742, 704), (668, 742), (646, 710), (590, 683), (533, 711), (492, 828), (418, 828)]
CROPS = [(335, 1090), (385, 1052), (500, 1043), (590, 1047), (608, 1062), (585, 1102), (510, 1148), (420, 1155), (355, 1122)]
# Crowns of the leafy trees and bushes: middle, half the width and half the height. Those further back come first.
CROWNS = [
    (131, 771, 24, 20), (98, 953, 35, 31), (1749, 949, 43, 39), (159, 1003, 32, 27), (663, 1034, 33, 31), (943, 1039, 41, 39), (1235, 1045, 40, 37),
    (1417, 1055, 36, 34), (153, 1074, 42, 39), (1754, 1076, 29, 27), (1012, 1078, 34, 31), (239, 1079, 42, 41), (1142, 1101, 32, 29), (1686, 1102, 40, 36),
    (631, 1115, 28, 28), (925, 1119, 30, 28), (1271, 1184, 42, 40), (205, 1188, 33, 32), (271, 1193, 45, 42), (780, 1203, 43, 42),
]
# What stands in front of the wheat. Wheat right beside it stays where it is, so it never slides over a roof.
SOLID = [[(485, 835), (493, 822), (532, 710), (590, 682), (647, 709), (675, 742), (675, 835)], [(664, 700), (740, 700), (740, 870), (664, 870)], [(330, 700), (420, 716), (430, 790), (410, 830), (330, 830)], [(410, 818), (495, 818), (495, 860), (410, 860)]]


def area(*outlines: list[tuple[float, float]]) -> np.ndarray:
    mask = Image.new("L", (WIDTH, HEIGHT))
    for outline in outlines:
        ImageDraw.Draw(mask).polygon(outline, fill=1)
    return np.asarray(mask) > 0


def cut_crown(painting: np.ndarray, tree: tuple[float, float, float, float], others: np.ndarray) -> tuple[slice, slice, np.ndarray]:
    """What belongs to the crown of a tree, from 0 to 1. Each pixel of the painting goes to whichever its color is like: the
    middle of the crown, or the ground and the trunk around it."""
    x, y, wide, high = (v * FINER for v in tree)
    box = tuple(slice(max(0, int(m - r * 1.7)), int(m + r * 1.7)) for m, r in ((y, high), (x, wide)))
    part = painting[box]
    down, right = np.mgrid[box]
    away = np.hypot((right - x) / wide, (down - y) / high)
    red, green, blue = np.moveaxis(ndimage.gaussian_filter(part, (1.0, 1.0, 0)) + 4.0, 2, 0)
    color = np.dstack([np.log(red / green) * 3.0, np.log(blue / green) * 1.5, np.log(green) * 0.6])
    rng = np.random.default_rng(1)
    pick = lambda where, count: color[where][rng.permutation(where.sum())[:count]]  # noqa: E731
    leaves, ground = pick(away < 0.8, 2500), pick((away > 1.18) & (away < 1.65) & ~others[box], 2500)
    _, near = cKDTree(np.vstack([leaves, ground])).query(color.reshape(-1, 3), k=21)
    like = (near < len(leaves)).mean(axis=1).reshape(away.shape)
    like = ndimage.gaussian_filter(like, 0.8) + np.clip((1.0 - away) * 1.6, -0.5, 0.5)
    crown = ndimage.binary_opening((like > 0.5) & (away < 1.22), iterations=1)
    parts, _ = ndimage.label(crown)
    # One pixel more takes the dark rim of the leaves along, which would stay behind as a ring otherwise.
    crown = ndimage.binary_dilation(ndimage.binary_fill_holes(parts == np.bincount(parts[crown]).argmax()))
    return *box, crown.astype(float)


def shrink(mask: np.ndarray) -> np.ndarray:
    """From the size of the painting to the size of the map, with soft edges."""
    return np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).resize((WIDTH, HEIGHT), Image.BOX)).astype(float) / 255


def cut(painting: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """What is cut out at the size of the map, and how it moves."""
    picture = np.asarray(Image.fromarray(painting.astype(np.uint8)).resize((WIDTH, HEIGHT), Image.LANCZOS)).astype(float)
    red, green, blue = np.moveaxis(picture, 2, 0)
    light = picture.max(axis=2)
    down, right = np.mgrid[0:HEIGHT, 0:WIDTH]
    fine_down, fine_right = np.mgrid[0:painting.shape[0], 0:painting.shape[1]]
    cover = np.zeros((HEIGHT, WIDTH))
    moves = np.zeros((HEIGHT, WIDTH, 4))

    def add(mask: np.ndarray, how: np.ndarray) -> None:
        """Adds a cutout and lets its movement reach beyond its edges."""
        away, nearest = ndimage.distance_transform_edt(mask < 0.5, return_indices=True)
        reached = away < REACH
        # What is there already keeps its place, except where the new thing stands in front.
        free = reached & ((cover < 0.5) & (moves[..., :3].sum(axis=2) == 0) | (mask >= 0.5) | (away < 3))
        moves[free] = how[nearest[0][free], nearest[1][free]]
        np.maximum(cover, mask, out=cover)

    crowns = np.zeros(painting.shape[:2], bool)
    for x, y, wide, high in CROWNS:
        crowns |= np.hypot((fine_right / FINER - x) / wide, (fine_down / FINER - y) / high) < 1.08
    for tree in CROWNS:
        rows, columns, crown = cut_crown(painting, tree, crowns)
        mask = np.zeros(painting.shape[:2])
        mask[rows, columns] = crown
        x, y, wide, high = tree
        # The crown swings on its trunk: hardly at the bottom, most at the top. Trees that touch swing together.
        bend = np.clip(0.62 - 0.38 * (down - y) / high, 0.2, 1.0) * 0.55
        phase = 0.1 + 0.8 * ((round(x / 160) * 0.37 + round(y / 160) * 0.21) % 1.0)
        add(shrink(mask), np.dstack([bend, np.ones_like(bend), np.zeros_like(bend), np.full_like(bend, phase)]))

    solid = area(*SOLID)
    golden = area(WHEAT) & ~solid & (red > green + 8) & (green > blue + 25)
    golden = ndimage.binary_opening(ndimage.binary_closing(golden, iterations=2), iterations=1)
    golden |= ndimage.binary_dilation(golden, iterations=3) & area(WHEAT) & ~solid & (red > green - 4) & (green > blue + 25)
    parts, count = ndimage.label(golden)
    golden = np.isin(parts, 1 + np.flatnonzero(ndimage.sum(golden, parts, range(1, count + 1)) > 60))
    free = np.clip((ndimage.distance_transform_edt(~solid) - 1.0) / 16.0, 0.0, 1.0)
    none = np.zeros_like(free)
    add(np.clip(ndimage.gaussian_filter(golden.astype(float), 0.6), 0, 1), np.dstack([free, none, free, none]))

    crops = area(CROPS) & (green > red - 4)
    add(np.clip(ndimage.gaussian_filter(crops.astype(float), 0.6) * 1.2, 0, 1), np.dstack([none + 0.45, none + 0.3, none, none]))

    near = np.zeros((HEIGHT, WIDTH), bool)
    for x, y, radius in FLOWERS:
        near |= (right - x) ** 2 + (down - y) ** 2 < radius ** 2
    colorful = (light > 180) | (light - picture.min(axis=2) > 70)  # path stones are neither
    petals = near & colorful & (red >= green - 6) & (light > 140) & (light > ndimage.gaussian_filter(light, 14) + 18)
    add(np.clip(ndimage.gaussian_filter(ndimage.binary_dilation(petals).astype(float), 0.7) * 1.1, 0, 1), np.dstack([none + 0.8, none + 0.2, none, none]))
    return cover, moves


def fill(picture: np.ndarray, cover: np.ndarray) -> np.ndarray:
    """The ground behind the cutouts: what is right beside them, mirrored at the edge."""
    taken = ndimage.binary_dilation(cover > 0.02, iterations=2)
    away, (edge_down, edge_right) = ndimage.distance_transform_edt(taken, return_indices=True)
    down, right = np.mgrid[0:HEIGHT, 0:WIDTH]
    from_down, from_right = np.clip(2 * edge_down - down, 0, HEIGHT - 1), np.clip(2 * edge_right - right, 0, WIDTH - 1)
    clean = ~taken[from_down, from_right]
    ground = np.where(clean[..., None], picture[from_down, from_right], picture[edge_down, edge_right])
    # Only what can show is kept, so the file stays small.
    near = ndimage.binary_dilation(cover > 0.0, iterations=2) & (ndimage.distance_transform_edt(cover > 0.98) < REACH)
    return np.where(near[..., None], ground, 0.0)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true")
    ground = Image.open(ASSETS / "map_ground.jpg").convert("RGB")
    small = np.asarray(ground.resize((WIDTH, HEIGHT), Image.LANCZOS)).astype(float)
    cover, moves = cut(np.asarray(ground).astype(float))
    behind = fill(small, cover)
    Image.fromarray(np.dstack([behind, cover * 255]).round().astype(np.uint8)).save(ASSETS / "wind_cut.png", optimize=True)
    # Shrunk without mixing: a mean of two trees' swings would be that of neither.
    Image.fromarray((moves[1::2, 1::2] * 255).round().astype(np.uint8)).save(ASSETS / "wind_moves.png", optimize=True)
    print("cut out: %.1f%% of the map" % (100 * (cover > 0.5).mean()))
    if parser.parse_args().check:
        alone = small * cover[..., None] + np.array([255, 60, 200]) * (1 - cover[..., None])
        without = np.where((behind.sum(axis=2) > 0)[..., None], behind, np.where((cover > 0.5)[..., None], 0, small))
        Image.fromarray(np.vstack([alone, without]).clip(0, 255).astype(np.uint8)).save(ROOT / "captures/new/wind_check.png")
