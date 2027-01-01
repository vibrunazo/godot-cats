"""Gives every blade of grass from `terrain.afdesign` the surface of a real leaf, inside its own shape and under its own shading.

    python tools/affinity/build.py ground_parts --preview --only blades_1 blades_2 blades_3 blades_4
    python tools/ground/blades.py <working folder>/out [--look look.jpg]

Affinity exports the blades four times as large as the design, once drawn in black and once in white. Those two give the bevel,
the inner shadow and the soft shadow on the ground for any color (see `build.py`). This script finds the line through the
middle of each blade and paints along it: a fold with a light and a dark side, fine veins, a dark root and a drier tip.
Nearly all blades of the design are strongly curved, which looked restless in a meadow. Sheets 1 and 2 keep them as they are,
and 3 and 4, which hold the same blades again, straighten each by its own amount (`STRAIGHTER`).
The result is `parts/blades.png`, one blade per cell of 320 pixels, and `parts/blades.json` with the root, the direction and
the length of each, so a blade can be planted with its root in a place.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import NamedTuple

import numpy as np
from PIL import Image
from scipy import ndimage

PARTS: Path = Path(__file__).resolve().parent / "parts"
## Cells of the sheets from Affinity and of the finished one, in pixels.
SHEET_CELL: int = 408
CELL: int = 320
ACROSS: int = 17
## Toward the light in every design: the top left.
LIGHT: np.ndarray = np.array([-0.7071, -0.7071])
## How much of its bend a straightened blade keeps: 0 is a straight line, 1 the curve of the design.
STRAIGHTER: tuple[float, float] = (0.05, 0.5)


class Line(NamedTuple):
    """The line through the middle of a blade, measured from the straight way between its ends."""
    root: np.ndarray
    tip: np.ndarray
    ahead: np.ndarray
    aside: np.ndarray
    ## Places along the straight way, and how far the blade lies beside it and how wide it is on each side there.
    places: np.ndarray
    middle: np.ndarray
    half: np.ndarray


def line(mask: np.ndarray) -> Line:
    ys, xs = np.nonzero(mask)
    points = np.stack([xs, ys], 1).astype(float)
    # A blade is thicker toward its root.
    _, axes = np.linalg.eigh(np.cov(points.T))
    t = (points - points.mean(0)) @ axes[:, 1]
    root_first = axes[:, 1] * (1 if np.mean(((t - t.mean()) / t.std()) ** 3) > 0 else -1)
    a = points[np.argmax(((points - points.mean(0)) ** 2).sum(1))]
    b = points[np.argmax(((points - a) ** 2).sum(1))]
    if root_first @ (b - a) < 0:
        a, b = b, a
    chord = np.linalg.norm(b - a)
    ahead = (b - a) / chord
    aside = np.array([-ahead[1], ahead[0]])
    t, s = (points - a) @ ahead, (points - a) @ aside
    bins = np.clip((t / chord * 40).astype(int), 0, 39)
    count = np.maximum(np.bincount(bins, minlength=40), 1)
    middle = ndimage.gaussian_filter1d(np.bincount(bins, s, 40) / count, 1.5, mode="nearest")
    low, high = np.full(40, np.inf), np.full(40, -np.inf)
    np.minimum.at(low, bins, s)
    np.maximum.at(high, bins, s)
    half = ndimage.gaussian_filter1d(np.where(np.isfinite(low), (high - low) / 2, 1.0), 1.0, mode="nearest") + 0.5
    return Line(a, b, ahead, aside, (np.arange(40) + 0.5) / 40 * chord, middle, half)


def along(shape: tuple[int, int], blade: Line) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """For every pixel how far along the blade it lies (0 root, 1 tip), how far across (-1 to 1) and the way across."""
    slope = np.gradient(blade.middle, blade.places)
    path = np.concatenate([[0], np.cumsum(np.hypot(np.diff(blade.places), np.diff(blade.middle)))])
    yy, xx = np.mgrid[: shape[0], : shape[1]]
    tt = (xx - blade.root[0]) * blade.ahead[0] + (yy - blade.root[1]) * blade.ahead[1]
    ss = (xx - blade.root[0]) * blade.aside[0] + (yy - blade.root[1]) * blade.aside[1]
    u = np.interp(tt, blade.places, path / path[-1])
    v = np.clip((ss - np.interp(tt, blade.places, blade.middle)) / np.interp(tt, blade.places, blade.half), -1, 1)
    bend = np.interp(tt, blade.places, slope)[..., None]
    way = (blade.aside - bend * blade.ahead) / np.sqrt(1 + bend**2)
    return u, v, way


def straightened(pictures: list[np.ndarray], blade: Line, keep: float) -> list[np.ndarray]:
    """The same blade with only `keep` of its bend, as long from end to end as before, its shading bent along with it."""
    places, slope = blade.places, np.gradient(blade.middle, blade.places)
    step = np.hypot(np.diff(places), np.diff(blade.middle))
    # Every piece of the blade keeps its length, so it gets longer from end to end; `k` makes up for that.
    new_places = places[0] + np.concatenate([[0], np.cumsum(np.sqrt(step**2 - (keep * np.diff(blade.middle)) ** 2))])
    new_middle = keep * blade.middle
    new_slope = np.gradient(new_middle, new_places)
    k = (new_places[-1] - new_places[0]) / (places[-1] - places[0])
    yy, xx = np.mgrid[: pictures[0].shape[0], : pictures[0].shape[1]]
    t = ((xx - blade.root[0]) * blade.ahead[0] + (yy - blade.root[1]) * blade.ahead[1]) * k
    s = ((xx - blade.root[0]) * blade.aside[0] + (yy - blade.root[1]) * blade.aside[1]) * k
    # The nearest place on the new line, and how far beside and beyond it the pixel lies.
    bend = np.interp(t, new_places, new_slope)
    off = (s - np.interp(t, new_places, new_middle)) / (1 + bend**2)
    foot = np.clip(t + off * bend, new_places[0], new_places[-1])
    bend = np.interp(foot, new_places, new_slope)
    size = np.sqrt(1 + bend**2)
    dt, ds = t - foot, s - np.interp(foot, new_places, new_middle)
    beyond, beside = (dt + bend * ds) / size, (ds - bend * dt) / size
    # The same place on the blade of the design.
    old = np.interp(foot, new_places, places)
    bend = np.interp(old, places, slope)
    size = np.sqrt(1 + bend**2)
    t = old + (beyond - bend * beside) / size
    s = np.interp(old, places, blade.middle) + (bend * beyond + beside) / size
    x = blade.root[0] + t * blade.ahead[0] + s * blade.aside[0]
    y = blade.root[1] + t * blade.ahead[1] + s * blade.aside[1]
    bent = []
    for picture in pictures:
        full = np.dstack([picture[..., :3] * picture[..., 3:], picture[..., 3]])
        full = np.dstack([ndimage.map_coordinates(full[..., i], [y, x], order=1) for i in range(4)])
        bent.append(np.dstack([full[..., :3] / np.maximum(full[..., 3:], 1e-4), full[..., 3]]))
    return bent


def body_of(white: np.ndarray) -> tuple[np.ndarray, np.ndarray | None]:
    """The blade without its shadow, and the pixels of the largest piece of it."""
    body = np.clip((white[..., :3].mean(2) * white[..., 3] - 0.25) / 0.35, 0, 1)
    label, found = ndimage.label(body > 0.5)
    return body, label == 1 + int(np.argmax(ndimage.sum_labels(body, label, range(1, found + 1)))) if found else None


def surface(u: np.ndarray, v: np.ndarray, way: np.ndarray, rng: np.random.Generator) -> np.ndarray:
    """The color of a leaf before any shading."""
    fresh = np.array([0.27, 0.55, 0.17]) * rng.uniform(0.88, 1.12) + rng.normal(0, 0.012, 3)
    deep, dry = np.array([0.13, 0.36, 0.11]), np.array([0.66, 0.62, 0.30])
    color = deep + (fresh - deep) * np.clip(u / 0.6, 0, 1)[..., None] ** 0.8
    # The tip dries first, on some blades a good part of them.
    dried = np.clip((u - rng.uniform(0.62, 0.95)) / 0.3, 0, 1) * rng.uniform(0.35, 0.9)
    color = color + (dry - color) * dried[..., None]
    # Folded along the middle: the side that faces the light is brighter.
    facing = np.tanh(v * 2.5) * (way @ LIGHT)
    light = 1 + 0.20 * facing
    # The rib in the middle, pale with a thin shade beside it, and the veins that run along with it.
    light += 0.24 * np.exp(-((v / 0.13) ** 2)) - 0.10 * np.exp(-(((np.abs(v) - 0.3) / 0.12) ** 2))
    light += 0.07 * np.cos(v * np.pi * 4.5 + rng.uniform(0, 1)) * np.clip(1.2 - u, 0, 1)
    streaks = ndimage.gaussian_filter(rng.standard_normal((64, 24)), (7, 0.7))
    light += 0.10 * ndimage.map_coordinates(streaks / streaks.std(), [u * 63, (v + 1) * 11.5], order=1)
    spots = ndimage.gaussian_filter(rng.standard_normal(u.shape), 1.6)
    brown = np.clip(spots / spots.std() - 1.9, 0, 1)[..., None] * 0.5
    color = color * light[..., None]
    return color + (np.array([0.45, 0.38, 0.17]) - color) * brown


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sheets", type=Path, help="folder with blades_black_1.png, blades_white_1.png and so on")
    parser.add_argument("--look", type=Path, help="also save some of them enlarged")
    args = parser.parse_args()
    rng, bends = np.random.default_rng(5), np.random.default_rng(6)
    cells: list[np.ndarray] = []
    facts: list[dict[str, float]] = []
    for number in range(1, 5):
        black, white = (np.asarray(Image.open(args.sheets / f"blades_{n}_{number}.png").convert("RGBA"), np.float32) / 255 for n in ("black", "white"))
        for y in range(0, black.shape[0] - SHEET_CELL + 1, SHEET_CELL):
            for x in range(0, black.shape[1] - SHEET_CELL + 1, SHEET_CELL):
                b, w = black[y : y + SHEET_CELL, x : x + SHEET_CELL], white[y : y + SHEET_CELL, x : x + SHEET_CELL]
                body, mask = body_of(w)
                if mask is None:
                    continue
                if number > 2:
                    b, w = straightened([b, w], line(mask), bends.uniform(*STRAIGHTER))
                    body, mask = body_of(w)
                blade = line(mask)
                u, v, way = along(mask.shape, blade)
                ys, xs = np.nonzero(mask)
                gain, lift = w[..., :3] - b[..., :3], b[..., :3]
                color = np.clip(surface(u, v, way, rng) * gain + lift * 0.6, 0, 1)
                # The soft shadow around the blade stays black, but weaker, since thousands of them add up; the root sinks into the grass.
                alpha = (body + (1 - body) * w[..., 3] * 0.4) * np.clip(0.25 + u / 0.22, 0, 1)
                color = color * (body / np.maximum(body + (1 - body) * w[..., 3] * 0.4, 1e-4))[..., None]
                cy, cx = (int(round(n)) for n in (ys.mean(), xs.mean()))
                top, left = (int(np.clip(n - CELL // 2, 0, SHEET_CELL - CELL)) for n in (cy, cx))
                cut = np.s_[top : top + CELL, left : left + CELL]
                cells.append(np.dstack([color, alpha])[cut])
                facts.append({"x": round(float(blade.root[0] - left), 1), "y": round(float(blade.root[1] - top), 1),
                              "middle_x": round(float(xs.mean() - left), 1), "middle_y": round(float(ys.mean() - top), 1),
                              "way": round(float(np.arctan2(blade.ahead[1], blade.ahead[0])), 3), "length": round(float(np.linalg.norm(blade.tip - blade.root)), 1),
                              "bend": round(float(np.abs(blade.middle).max() / np.linalg.norm(blade.tip - blade.root)), 3)})
    rows = -(-len(cells) // ACROSS)
    sheet = np.zeros((rows * CELL, ACROSS * CELL, 4), np.float32)
    for i, cell in enumerate(cells):
        y, x = i // ACROSS * CELL, i % ACROSS * CELL
        sheet[y : y + CELL, x : x + CELL] = cell
    Image.fromarray((sheet * 255 + 0.5).astype(np.uint8)).save(PARTS / "blades.png", optimize=True)
    (PARTS / "blades.json").write_text(json.dumps(facts, separators=(",", ":")) + "\n", encoding="utf8")
    print(len(cells), "blades,", "length", *np.percentile([f["length"] for f in facts], (5, 50, 95)).round())
    print("bend as they are", *np.percentile([f["bend"] for f in facts[: len(facts) // 2]], (5, 50, 95)).round(2), "and straightened", *np.percentile([f["bend"] for f in facts[len(facts) // 2 :]], (5, 50, 95)).round(2))
    if args.look:
        out = Image.new("RGB", (1260, 640), (56, 105, 41))
        for i, cell in enumerate(cells[:: len(cells) // 24][:24]):
            image = Image.fromarray((cell * 255).astype(np.uint8)).crop((60, 60, 260, 260))
            out.paste(image, (5 + i % 6 * 208, 5 + i // 6 * 158 - 20), image)
        out.save(args.look, quality=93)


if __name__ == "__main__":
    main()
