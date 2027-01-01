"""Lays out the ground of a level as one picture, without tiles: first the road, then the grass that grows around and over its edge.

    python tools/ground/build.py Map01                              # writes assets/ground/Map01.jpg, which the level shows
    python tools/ground/build.py Map01 captures/ground/try.jpg      # to try something out, see tools/capture/show_ground.py

It reads the road from `TileRoad` in the scene of the level, so a level whose road changes needs its picture again
(`playtest_ground.gd` notices that). It takes about a minute.
The road keeps the shading of the road tiles in `terrain.afdesign`: a sunken bevel and a soft inner shadow. Affinity exports the
tiles once filled with black and once with white (`tools/affinity/ground_parts.js`), and since every layer effect changes a color
in a straight line, those two give the shading for any material: `color * (white - black) + black`.
The blades come from `blades.py`, the details from `ground_details.js`, all as PNGs in `parts/`.
`paint/` has a meadow and an earth painted by Nano Banana. They are not used, since they looked like another game.
"""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import NamedTuple

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT: Path = Path(__file__).resolve().parent.parent.parent
CELL: int = 128
## Pixels per pixel of the game, while working and in the finished picture. The `Ground` node in Map.tscn undoes the second.
SCALE: int = 2
FINISHED: float = 1.5
## The size of a level that fits the screen, in pixels of the game.
LEVEL: tuple[int, int] = (1664, 768)
## Ground around the level: a little at the left and the top for when the camera shakes, and at the right and below what wide
## phones and tablets show beside the level. Even longer screens see it mirrored, which works as long as no road is in it.
BEFORE: int = 32
RIGHT: int = 320
BELOW: int = 640


def road_cells(level: str) -> dict[tuple[int, int], tuple[int, int]]:
    """The road tiles of a level: cell -> place in the tile sheet."""
    text = (ROOT / f"scenes/maps/{level}.tscn").read_text(encoding="utf8")
    block = text[text.index('[node name="TileRoad"'):]
    data = [int(v) for v in re.search(r"tile_data = PackedInt32Array\(([^)]*)", block)[1].split(",")]
    return {(p & 0xFFFF, p >> 16): (source >> 16, row & 0xFFFF) for p, source, row in zip(data[::3], data[1::3], data[2::3])}


def read(path: Path) -> np.ndarray:
    return np.asarray(Image.open(path).convert("RGBA"), np.float32) / 255


def noise(rng: np.random.Generator, shape: tuple[int, int], size: float) -> np.ndarray:
    """Soft random hills about `size` pixels wide, evenly spread from 0 to 1."""
    h, w = (max(4, int(n / size) + 3) for n in shape)
    field = ndimage.zoom(rng.random((h, w)), (shape[0] / (h - 2), shape[1] / (w - 2)), order=3)[: shape[0], : shape[1]]
    low, high = np.percentile(field[::8, ::8], (2, 98))
    return np.clip((field - low) / (high - low), 0, 1).astype(np.float32)


def put(ground: np.ndarray, piece: np.ndarray, x: float, y: float, tint: np.ndarray, strength: float = 1.0) -> None:
    """Lays a piece on the ground with its middle at x, y."""
    h, w = piece.shape[:2]
    left, top = int(x - w / 2), int(y - h / 2)
    a, b = max(left, 0), max(top, 0)
    c, d = min(left + w, ground.shape[1]), min(top + h, ground.shape[0])
    if c <= a or d <= b:
        return
    cut = piece[b - top : d - top, a - left : c - left]
    alpha = cut[..., 3:] * strength
    ground[b:d, a:c] = ground[b:d, a:c] * (1 - alpha) + np.minimum(cut[..., :3] * tint, 1) * alpha


class Blade(NamedTuple):
    picture: np.ndarray
    ## The root in the picture, and where the middle and the tip lie from there, in pixels of the ground.
    root: tuple[float, float]
    middle: tuple[float, float]
    tip: tuple[float, float]


class Meadow:
    """Plants blades by their root. Each blade was drawn lying its own way, so the light comes from the top left on all of them."""

    CELL: int = 320
    ## Sizes of a blade beside each other, 1 is the usual one.
    SIZES: tuple[float, ...] = (0.8, 1.0, 1.2, 1.45)

    def __init__(self, parts: Path, rng: np.random.Generator, short: float) -> None:
        """`short` is the size of the usual blade, 1 is that of the design."""
        self.rng, self.short = rng, short
        sheet = Image.open(parts / "blades.png")
        facts = json.loads((parts / "blades.json").read_text(encoding="utf8"))
        across = sheet.width // self.CELL
        self.ways = np.array([f["way"] for f in facts])
        self.sizes: list[list[Blade]] = []
        for size in self.SIZES:
            # The sheet is four times as large as the design.
            k, row = size * short * SCALE / 4, []
            for i, f in enumerate(facts):
                x, y = i % across * self.CELL, i // across * self.CELL
                small = sheet.crop((x, y, x + self.CELL, y + self.CELL)).resize((round(self.CELL * k),) * 2, Image.LANCZOS)
                left, top, right, bottom = small.getchannel("A").point(lambda a: 255 if a > 4 else 0).getbbox()
                picture = np.asarray(small.crop((left, top, right, bottom)), np.float32) / 255
                reach = f["length"] * k
                row.append(Blade(picture, (f["x"] * k - left, f["y"] * k - top), ((f["middle_x"] - f["x"]) * k, (f["middle_y"] - f["y"]) * k), (np.cos(f["way"]) * reach, np.sin(f["way"]) * reach)))
            self.sizes.append(row)

    def pick(self, way: float, size: int) -> Blade:
        off = np.abs((self.ways - way + np.pi) % (2 * np.pi) - np.pi)
        return self.sizes[size][int(self.rng.choice(np.argpartition(off, 8)[:8]))]

    def plant(self, ground: np.ndarray, x: float, y: float, blade: Blade, tint: np.ndarray, strength: float = 1.0) -> None:
        h, w = blade.picture.shape[:2]
        put(ground, blade.picture, x - blade.root[0] + w / 2, y - blade.root[1] + h / 2, tint, strength)


def grow(ground: np.ndarray, meadow: Meadow, room: np.ndarray, rng: np.random.Generator) -> None:
    """A meadow from single blades, all rooted in the grass: short ones everywhere, tufts where it grows well, and a fringe along
    the road. `room` is the distance to the road, below zero on it. Tips may hang over its edge, but only as far as `over`."""
    h, w = room.shape
    sun, lush, patchy = noise(rng, room.shape, 620), noise(rng, room.shape, 380) * 0.65 + noise(rng, room.shape, 150) * 0.35, noise(rng, room.shape, 130)
    lean = noise(rng, room.shape, 500) * 2 * np.pi
    warm = np.array([1.14, 1.0, 0.86])
    # Short blades cover less, so there are more of them, and everything about a tuft is closer together.
    short = meadow.short
    places = h * w / short**2

    def reaches(x: float, y: float, blade: Blade, over: float) -> bool:
        ends = [(int(x + part[0]), int(y + part[1])) for part in (blade.middle, blade.tip)]
        return all(room[row, column] > -over * SCALE for column, row in ends if 0 <= column < w and 0 <= row < h)

    def tint(x: int, y: int) -> np.ndarray:
        dusty = np.clip(1 - room[y, x] / (30 * SCALE), 0, 1) * 0.35 + sun[y, x] * 0.5
        return 1 + (warm - 1) * dusty

    for _ in range(int(places / 300)):
        x, y = int(rng.integers(w)), int(rng.integers(h))
        if room[y, x] < 2:
            continue
        blade = meadow.pick(lean[y, x] + rng.normal(0, 0.9), int(rng.integers(2)))
        if reaches(x, y, blade, 5 * short):
            meadow.plant(ground, x, y, blade, tint(x, y) * rng.uniform(0.78, 1.06), 0.5 + 0.3 * sun[y, x])
    tufts: list[tuple[int, int, float, bool]] = []
    for _ in range(int(places / 2300)):
        x, y = int(rng.integers(w)), int(rng.integers(h))
        if room[y, x] > 6 * SCALE * short and rng.random() < lush[y, x] ** 2.4:
            tufts.append((x, y, lush[y, x], False))
    rim = np.argwhere((room > 1) & (room < 4))
    for y, x in rim[rng.permutation(len(rim))[: int(len(rim) / (60 * short))]]:
        if rng.random() < 0.25 + 0.9 * patchy[y, x] ** 1.5:
            tufts.append((int(x), int(y), patchy[y, x], True))
    slope_y, slope_x = np.gradient(ndimage.gaussian_filter(room, 4))
    for x, y, rich, edge in sorted(tufts, key=lambda place: place[1]):
        outward = np.arctan2(-slope_y[y, x], -slope_x[y, x])
        to_road = np.array([np.cos(outward), np.sin(outward)])
        count = int(rng.integers(3, 6) + 2 * rich) if edge else int(rng.integers(6, 11) + 5 * rich)
        for i in range(count):
            light = 0.86 + 0.34 * (i + 1) / count
            way = outward + rng.normal(0, 0.6) if edge else rng.uniform(0, 2 * np.pi)
            over = (rng.uniform(4, 15) if edge else 5.0) * short
            # A blade that would reach too far over the road is swapped for a shorter one.
            for size in range(int(rng.integers(0, 3)) + (rich > 0.6), -1, -1):
                blade = meadow.pick(way, size)
                root = np.array([x + rng.normal(0, 3 * short), y + rng.normal(0, 2.5 * short)])
                if edge:
                    # Rooted as far back in the grass as it takes for only the tip to hang over the edge.
                    root += np.array([-to_road[1], to_road[0]]) * rng.normal(0, 9 * short) - to_road * max(0.0, float(to_road @ blade.tip) - over * SCALE)
                column, row = int(np.clip(root[0], 0, w - 1)), int(np.clip(root[1], 0, h - 1))
                if room[row, column] > 1 and reaches(root[0], root[1], blade, over + 2 * short):
                    meadow.plant(ground, root[0], root[1], blade, tint(x, y) * light, 0.92)
                    break


def build(level: str, parts: Path, seed: int, short: float) -> Image.Image:
    rng = np.random.default_rng(seed)
    shape = ((BEFORE + LEVEL[1] + BELOW) * SCALE, (BEFORE + LEVEL[0] + RIGHT) * SCALE)
    black, white = read(parts / "road_black.png"), read(parts / "road_white.png")
    tile, before = CELL * SCALE, BEFORE * SCALE
    alpha, gain, lift, inside = np.zeros(shape, np.float32), np.ones((*shape, 3), np.float32), np.zeros((*shape, 3), np.float32), np.zeros(shape, bool)
    for (cx, cy), (tx, ty) in road_cells(level).items():
        here = np.s_[before + cy * tile : before + (cy + 1) * tile, before + cx * tile : before + (cx + 1) * tile]
        from_sheet = np.s_[ty * tile : (ty + 1) * tile, tx * tile : (tx + 1) * tile]
        b, w = black[from_sheet], white[from_sheet]
        alpha[here], gain[here], lift[here] = b[..., 3], w[..., :3] - b[..., :3], b[..., :3]
        inside[here] = b[..., 3] > 0.99
    room = ndimage.distance_transform_edt(~inside) - ndimage.distance_transform_edt(inside)
    # What shows between the blades: the shade at the foot of the grass.
    grain = ndimage.gaussian_filter(rng.standard_normal(shape), 1.1)
    ground = (np.array([0.17, 0.40, 0.125]) + np.array([0.07, 0.10, 0.03]) * noise(rng, shape, 620)[..., None]) * (1 + 0.06 * grain / grain.std())[..., None]

    # Dry, trodden grass along the road.
    worn = np.clip(1 - room / (26 * SCALE * (0.5 + noise(rng, shape, 120))), 0, 1)[..., None] * 0.3
    ground = ground * (1 - worn) + (ground.mean(2, keepdims=True) * np.array([1.25, 1.12, 0.62])) * worn

    road = np.array([82, 82, 61]) / 255 * (1 + 0.07 * rng.standard_normal(shape))[..., None]
    ground = ground * (1 - alpha[..., None]) + np.clip(road * gain + lift, 0, 1) * alpha[..., None]

    grow(ground, Meadow(parts, rng, short), room, rng)
    details = read(parts / "details.png")
    plain = np.ones(3)
    for _ in range(shape[0] * shape[1] // 110000):
        x, y = rng.integers(shape[1]), rng.integers(shape[0])
        # Few where the cats stand, and few beside the level, where the veil turns daisies into gray dots.
        across, down = (x / SCALE - BEFORE) / LEVEL[0], (y / SCALE - BEFORE) / LEVEL[1]
        calm = (abs(across - 0.5) < 0.25 and 0.2 < down < 0.8) or across > 0.97 or down > 0.97
        if room[y, x] < 16 * SCALE or (calm and rng.random() < 0.7):
            continue
        kind = int(rng.choice(8, p=[0.16, 0.16, 0.13, 0.14, 0.14, 0.09, 0.09, 0.09]))
        for _ in range(int(rng.integers(2, 5)) if kind < 3 else 1):
            put(ground, details[:, kind * 64 : kind * 64 + 64], x + rng.normal(0, 26), y + rng.normal(0, 22), plain)
    picture = Image.fromarray((np.clip(ground, 0, 1) * 255 + 0.5).astype(np.uint8))
    return picture.resize((round(shape[1] * FINISHED / SCALE), round(shape[0] * FINISHED / SCALE)), Image.LANCZOS)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("level")
    parser.add_argument("out", type=Path, nargs="?", help="assets/ground/<level>.jpg if left out")
    parser.add_argument("--parts", type=Path, default=ROOT / "tools/ground/parts")
    parser.add_argument("--short", type=float, default=0.25, help="length of the blades, 1 is that of the design")
    parser.add_argument("--seed", type=int, default=3)
    args = parser.parse_args()
    out: Path = args.out or ROOT / f"assets/ground/{args.level}.jpg"
    out.parent.mkdir(parents=True, exist_ok=True)
    picture = build(args.level, args.parts, args.seed, args.short)
    picture.save(out, quality=90)
    print(f"{out} {picture.size} {out.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
