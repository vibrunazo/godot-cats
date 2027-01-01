"""Gives every blade of grass from `terrain.afdesign` the surface of a real leaf, inside its own shape and under its own shading.

    python tools/affinity/build.py ground_parts --preview --only blades_1 blades_2 blades_3 blades_4
    python tools/ground/blades.py <working folder>/out [--look look.jpg]

Affinity exports the blades four times as large as the design, once drawn in black and once in white. Those two give the bevel,
the inner shadow and the soft shadow on the ground for any color (see `build.py`). This script finds the line through the
middle of each blade and paints along it: a fold with a light and a dark side, fine veins, a dark root and a drier tip.
The result is `parts/blades.png`, one blade per cell of 320 pixels, and `parts/blades.json` with the root, the direction and
the length of each, so a blade can be planted with its root in a place.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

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


def along(mask: np.ndarray, root_first: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """For every pixel how far along the blade it lies (0 root, 1 tip), how far across (-1 to 1) and the way across; then both ends."""
    ys, xs = np.nonzero(mask)
    points = np.stack([xs, ys], 1).astype(float)
    a = points[np.argmax(((points - points.mean(0)) ** 2).sum(1))]
    b = points[np.argmax(((points - a) ** 2).sum(1))]
    if root_first @ (b - a) < 0:
        a, b = b, a
    chord = np.linalg.norm(b - a)
    t_way = (b - a) / chord
    s_way = np.array([-t_way[1], t_way[0]])
    t, s = (points - a) @ t_way, (points - a) @ s_way
    bins = np.clip((t / chord * 40).astype(int), 0, 39)
    count = np.maximum(np.bincount(bins, minlength=40), 1)
    middle = ndimage.gaussian_filter1d(np.bincount(bins, s, 40) / count, 1.5, mode="nearest")
    low, high = np.full(40, np.inf), np.full(40, -np.inf)
    np.minimum.at(low, bins, s)
    np.maximum.at(high, bins, s)
    half = ndimage.gaussian_filter1d(np.where(np.isfinite(low), (high - low) / 2, 1.0), 1.0, mode="nearest") + 0.5
    centers = (np.arange(40) + 0.5) / 40 * chord
    slope = np.gradient(middle, centers)
    path = np.concatenate([[0], np.cumsum(np.hypot(np.diff(centers), np.diff(middle)))])
    yy, xx = np.mgrid[: mask.shape[0], : mask.shape[1]]
    tt = (xx - a[0]) * t_way[0] + (yy - a[1]) * t_way[1]
    ss = (xx - a[0]) * s_way[0] + (yy - a[1]) * s_way[1]
    u = np.interp(tt, centers, path / path[-1])
    v = np.clip((ss - np.interp(tt, centers, middle)) / np.interp(tt, centers, half), -1, 1)
    bend = np.interp(tt, centers, slope)[..., None]
    way = (s_way - bend * t_way) / np.sqrt(1 + bend**2)
    return u, v, way, a, b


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
    rng = np.random.default_rng(5)
    cells: list[np.ndarray] = []
    facts: list[dict[str, float]] = []
    for number in range(1, 5):
        black, white = (np.asarray(Image.open(args.sheets / f"blades_{n}_{number}.png").convert("RGBA"), np.float32) / 255 for n in ("black", "white"))
        for y in range(0, black.shape[0] - SHEET_CELL + 1, SHEET_CELL):
            for x in range(0, black.shape[1] - SHEET_CELL + 1, SHEET_CELL):
                b, w = black[y : y + SHEET_CELL, x : x + SHEET_CELL], white[y : y + SHEET_CELL, x : x + SHEET_CELL]
                body = np.clip((w[..., :3].mean(2) * w[..., 3] - 0.25) / 0.35, 0, 1)
                label, found = ndimage.label(body > 0.5)
                if not found:
                    continue
                mask = label == 1 + int(np.argmax(ndimage.sum_labels(body, label, range(1, found + 1))))
                # A blade is thicker toward its root.
                ys, xs = np.nonzero(mask)
                points = np.stack([xs, ys], 1).astype(float)
                _, axes = np.linalg.eigh(np.cov(points.T))
                t = (points - points.mean(0)) @ axes[:, 1]
                root_first = axes[:, 1] * (1 if np.mean(((t - t.mean()) / t.std()) ** 3) > 0 else -1)
                u, v, way, root, tip = along(mask, root_first)
                gain, lift = w[..., :3] - b[..., :3], b[..., :3]
                color = np.clip(surface(u, v, way, rng) * gain + lift * 0.6, 0, 1)
                # The soft shadow around the blade stays black, but weaker, since thousands of them add up; the root sinks into the grass.
                alpha = (body + (1 - body) * w[..., 3] * 0.4) * np.clip(0.25 + u / 0.22, 0, 1)
                color = color * (body / np.maximum(body + (1 - body) * w[..., 3] * 0.4, 1e-4))[..., None]
                cy, cx = (int(round(n)) for n in (ys.mean(), xs.mean()))
                top, left = (int(np.clip(n - CELL // 2, 0, SHEET_CELL - CELL)) for n in (cy, cx))
                cut = np.s_[top : top + CELL, left : left + CELL]
                cells.append(np.dstack([color, alpha])[cut])
                facts.append({"x": round(float(root[0] - left), 1), "y": round(float(root[1] - top), 1),
                              "middle_x": round(float(xs.mean() - left), 1), "middle_y": round(float(ys.mean() - top), 1),
                              "way": round(float(np.arctan2(tip[1] - root[1], tip[0] - root[0])), 3), "length": round(float(np.linalg.norm(tip - root)), 1)})
    rows = -(-len(cells) // ACROSS)
    sheet = np.zeros((rows * CELL, ACROSS * CELL, 4), np.float32)
    for i, cell in enumerate(cells):
        y, x = i // ACROSS * CELL, i % ACROSS * CELL
        sheet[y : y + CELL, x : x + CELL] = cell
    Image.fromarray((sheet * 255 + 0.5).astype(np.uint8)).save(PARTS / "blades.png", optimize=True)
    (PARTS / "blades.json").write_text(json.dumps(facts, separators=(",", ":")) + "\n", encoding="utf8")
    print(len(cells), "blades,", "length", *np.percentile([f["length"] for f in facts], (5, 50, 95)).round())
    if args.look:
        out = Image.new("RGB", (1260, 640), (56, 105, 41))
        for i, cell in enumerate(cells[:: len(cells) // 24][:24]):
            image = Image.fromarray((cell * 255).astype(np.uint8)).crop((60, 60, 260, 260))
            out.paste(image, (5 + i % 6 * 208, 5 + i // 6 * 158 - 20), image)
        out.save(args.look, quality=93)


if __name__ == "__main__":
    main()
