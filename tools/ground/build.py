"""Lays out the ground of a level as one picture, without tiles, and puts the level's road on it.

    python tools/ground/build.py Map01 captures/ground/a.png                          # blades from terrain.afdesign
    python tools/ground/build.py Map01 b.png --grass tools/ground/paint/takes/grass.jpg --earth tools/ground/paint/takes/earth.jpg

The second one uses materials painted by Nano Banana 3 from the prompts in `paint/` (`gen image generate --engine nano-banana
--aspect 16:9 --size 2K --thinking high`, about $0.05 each). There is no seed, so the pictures are kept in `paint/takes/`.

The road keeps the shading of the road tiles in `terrain.afdesign`: a sunken bevel and a soft inner shadow. Affinity exports the
tiles once filled with black and once with white (`tools/affinity/ground_parts.js`), and since every layer effect changes a color
in a straight line, those two give the shading for any material: `color * (white - black) + black`.
Blades and details come from `ground_parts.js` and `ground_details.js`, as PNGs in `parts/`.
"""

from __future__ import annotations

import argparse
import re
from collections.abc import Callable
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT: Path = Path(__file__).resolve().parent.parent.parent
CELL: int = 128
## Pixels of the picture per pixel of the game.
SCALE: int = 2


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


def material(path: Path, shape: tuple[int, int]) -> np.ndarray:
    """A painted picture, scaled until it covers the ground."""
    image = Image.open(path).convert("RGB")
    k = max(shape[1] / image.width, shape[0] / image.height)
    image = image.resize((round(image.width * k), round(image.height * k)), Image.LANCZOS)
    x, y = (image.width - shape[1]) // 2, (image.height - shape[0]) // 2
    return np.asarray(image.crop((x, y, x + shape[1], y + shape[0])), np.float32) / 255


def calmed(ground: np.ndarray, contrast: float) -> np.ndarray:
    """The same picture with weaker fine contrast, so cats and mice stand out from it. Its broad light and dark areas stay."""
    broad = ndimage.gaussian_filter(ground, (12 * SCALE, 12 * SCALE, 0))
    return np.clip(broad + (ground - broad) * contrast, 0, 1)


def blades(parts: Path) -> list[tuple[np.ndarray, float, float]]:
    """Every blade with the direction it lies in, from 0 to pi, and its length."""
    found = []
    size = 102 * SCALE
    for sheet in sorted(parts.glob("blades_*.png")):
        image = read(sheet)
        for y in range(0, image.shape[0] - size + 1, size):
            for x in range(0, image.shape[1] - size + 1, size):
                blade = image[y : y + size, x : x + size]
                ys, xs = np.nonzero(blade[..., 3] > 0.75)
                if len(xs) < 20:
                    continue
                values, axes = np.linalg.eigh(np.cov(np.stack([xs, ys])))
                top, left = max(ys.min() - 24, 0), max(xs.min() - 24, 0)
                cut = blade[top : ys.max() + 24, left : xs.max() + 24]
                found.append((cut, float(np.arctan2(axes[1, 1], axes[0, 1]) % np.pi), float(np.sqrt(values[1]) * 3.5)))
    return found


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


class Meadow:
    """Scatters the blades: pick one that lies the wanted way, tint it for how high it stands."""

    def __init__(self, parts: Path, rng: np.random.Generator) -> None:
        self.rng = rng
        self.blades = blades(parts)
        self.ways = np.array([b[1] for b in self.blades])
        weight = sum(b[0][..., 3].sum() for b in self.blades)
        self.color: np.ndarray = sum((b[0][..., :3] * b[0][..., 3:]).sum((0, 1)) for b in self.blades) / weight

    def pick(self, way: float) -> tuple[np.ndarray, float, float]:
        off = np.abs((self.ways - way + np.pi / 2) % np.pi - np.pi / 2)
        return self.blades[int(self.rng.choice(np.argsort(off)[:10]))]

    def tuft(self, ground: np.ndarray, x: float, y: float, count: int, tint: np.ndarray, spread: tuple[float, float] = (0, 2 * np.pi)) -> None:
        """A bunch of blades that fan out from one point, the dark lower ones first."""
        for i in range(count):
            way = self.rng.uniform(*spread)
            cut, _, length = self.pick(way % np.pi)
            reach = length * self.rng.uniform(0.3, 0.55)
            light = 0.74 + 0.36 * i / count
            put(ground, cut, x + np.cos(way) * reach, y + np.sin(way) * reach, tint * light, 0.78)


def drawn_grass(meadow: Meadow, shape: tuple[int, int], clear: np.ndarray, rng: np.random.Generator) -> np.ndarray:
    """A meadow from single blades: short grass everywhere, and tufts where it grows well. `clear` is the distance to the road."""
    sun, lush = noise(rng, shape, 620), noise(rng, shape, 380) * 0.65 + noise(rng, shape, 150) * 0.35
    deep, bright = np.array([0.135, 0.40, 0.145]), np.array([0.30, 0.56, 0.20])
    ground = deep + (bright - deep) * (0.25 + 0.6 * sun[..., None])
    ground *= (1.06 - 0.16 * lush)[..., None]
    grain = ndimage.gaussian_filter(rng.standard_normal(shape), 1.1)
    ground *= (1 + 0.05 * grain / grain.std())[..., None]
    lean = noise(rng, shape, 500) * 2 * np.pi
    area = shape[0] * shape[1]
    fresh, dry = np.array([2.0, 1.55, 1.3]), np.array([3.3, 1.85, 1.45])
    for _ in range(area // 520):
        x, y = rng.integers(shape[1]), rng.integers(shape[0])
        if clear[y, x] < 4:
            continue
        cut, _, _ = meadow.pick((lean[y, x] + rng.normal(0, 0.7)) % np.pi)
        put(ground, cut, x, y, (fresh + (dry - fresh) * rng.random() * 0.3) * rng.uniform(0.7, 1.1), 0.3 + 0.3 * sun[y, x])
    spots = [(rng.integers(shape[1]), rng.integers(shape[0])) for _ in range(area // 2100)]
    for x, y in sorted(spots, key=lambda p: p[1]):
        if clear[y, x] < 26 or rng.random() > lush[y, x] ** 2.6 * 1.3:
            continue
        meadow.tuft(ground, x, y, int(rng.integers(7, 15)), fresh + (dry - fresh) * sun[y, x] * 0.35)
    return ground


def cells(path: Path, width: int, height: int) -> list[np.ndarray]:
    """The pieces of a sheet whose cells are `width` x `height` pixels of the game."""
    image, w, h = read(path), width * SCALE, height * SCALE
    return [image[y : y + h, x : x + w] for y in range(0, image.shape[0], h) for x in range(0, image.shape[1], w)]


def spread(rng: np.random.Generator, shape: tuple[int, int], count: int, apart: float, fits: Callable[[int, int], bool]) -> list[tuple[int, int]]:
    """Up to `count` random places that fit and keep their distance, from the back to the front."""
    found: list[tuple[int, int]] = []
    for _ in range(count * 30):
        x, y = int(rng.integers(shape[1])), int(rng.integers(shape[0]))
        if len(found) < count and fits(x, y) and all(np.hypot(x - a, y - b) > apart * SCALE for a, b in found):
            found.append((x, y))
    return sorted(found, key=lambda place: place[1])


def smooth_lawn(shape: tuple[int, int], rng: np.random.Generator) -> np.ndarray:
    """A lawn as smooth as the cats: low rises with a light side toward the top left, and a fill that darkens downwards on each."""
    height = noise(rng, shape, 760) * 0.7 + noise(rng, shape, 420) * 0.3
    step = np.clip((height - 0.36) / 0.28, 0, 1)
    rise = ndimage.gaussian_filter(step * step * (3 - 2 * step), 10 * SCALE)
    slope_y, slope_x = np.gradient(ndimage.gaussian_filter(rise, 8 * SCALE))
    facing = (slope_x + slope_y) * 40 * SCALE
    low, high = np.array([46, 122, 44]) / 255, np.array([70, 150, 54]) / 255
    ground = low + (high - low) * (0.2 + 0.45 * rise + 0.35 * height)[..., None]
    return ground * (1 + 0.11 * np.tanh(facing * 1.6))[..., None]


def resized(piece: np.ndarray, k: float) -> np.ndarray:
    image = Image.fromarray((piece * 255 + 0.5).astype(np.uint8))
    return np.asarray(image.resize((round(image.width * k), round(image.height * k)), Image.LANCZOS), np.float32) / 255


def plant(ground: np.ndarray, parts: Path, clear: np.ndarray, rng: np.random.Generator) -> None:
    """Grows tufts, flowers and pebbles in small groups on a smooth lawn: many at the sides, few where the cats stand."""
    h, w = clear.shape
    tufts, bits, plain = cells(parts / "tufts.png", 80, 80), cells(parts / "bits.png", 48, 48), np.ones(3)
    found: list[tuple[float, float, np.ndarray, float]] = []

    def side(x: int, y: int) -> bool:
        return abs(x / w - 0.5) > 0.37 or abs(y / h - 0.5) > 0.36

    def add(x: float, y: float, piece: np.ndarray, size: float, strength: float = 1.0) -> None:
        column, row = int(np.clip(x, 0, w - 1)), int(np.clip(y, 0, h - 1))
        if clear[row, column] > 13 * SCALE * size:
            found.append((x, y, resized(piece, size), strength))

    # A large tuft with smaller ones leaning on it, and now and then flowers or a stone beside them.
    for x, y in spread(rng, clear.shape, 17, 150, lambda x, y: clear[y, x] > 22 * SCALE and (side(x, y) or clear[y, x] < 36 * SCALE)):
        add(x, y, tufts[int(rng.integers(5))], rng.uniform(1.0, 1.3))
        for _ in range(int(rng.integers(1, 4))):
            way = rng.uniform(0, 2 * np.pi)
            add(x + np.cos(way) * rng.uniform(22, 36) * SCALE, y + np.sin(way) * rng.uniform(12, 22) * SCALE, tufts[int(rng.integers(5))], rng.uniform(0.6, 0.85))
        beside = rng.random()
        way = float(rng.choice([-1, 1]))
        if beside < 0.45:
            flower = int(rng.integers(3))
            for i in range(int(rng.integers(3, 6))):
                add(x + way * (30 + i * 7) * SCALE + rng.normal(0, 10), y + rng.normal(8, 13) * SCALE, bits[flower], rng.uniform(0.75, 1.05))
        elif beside < 0.8:
            add(x + way * 34 * SCALE, y + 9 * SCALE, bits[int(rng.choice([5, 7, 9]))], 1.15)
            add(x + way * 50 * SCALE, y + 15 * SCALE, bits[int(rng.choice([6, 8]))], 1.0)
    # Short grass in twos and threes everywhere, so the middle is not bare.
    for x, y in spread(rng, clear.shape, 34, 88, lambda x, y: clear[y, x] > 16 * SCALE):
        for _ in range(int(rng.integers(1, 4))):
            add(x + rng.normal(0, 17) * SCALE, y + rng.normal(0, 9) * SCALE, tufts[5 + int(rng.integers(3))], rng.uniform(0.75, 1.1), 0.8)
        if rng.random() < 0.18:
            add(x + 20 * SCALE, y, bits[int(rng.choice([1, 2, 3, 4]))], 0.9)
    for x, y, piece, strength in sorted(found, key=lambda place: place[1]):
        put(ground, piece, x, y, plain, strength)


def build(level: str, parts: Path, size: tuple[int, int], grass: Path | None, earth: Path | None, seed: int, contrast: float, smooth: bool) -> Image.Image:
    rng = np.random.default_rng(seed)
    shape = (size[1] * SCALE, size[0] * SCALE)
    black, white = read(parts / "road_black.png"), read(parts / "road_white.png")
    tile = CELL * SCALE
    alpha, gain, lift, inside = np.zeros(shape), np.ones((*shape, 3)), np.zeros((*shape, 3)), np.zeros(shape, bool)
    for (cx, cy), (tx, ty) in road_cells(level).items():
        here = np.s_[cy * tile : (cy + 1) * tile, cx * tile : (cx + 1) * tile]
        from_sheet = np.s_[ty * tile : (ty + 1) * tile, tx * tile : (tx + 1) * tile]
        b, w = black[from_sheet], white[from_sheet]
        alpha[here], gain[here], lift[here] = b[..., 3], w[..., :3] - b[..., :3], b[..., :3]
        inside[here] = b[..., 3] > 0.99
    clear = ndimage.distance_transform_edt(~inside)
    meadow = Meadow(parts, rng)
    if smooth:
        ground = smooth_lawn(shape, rng)
    else:
        ground = calmed(material(grass, shape), contrast) if grass else drawn_grass(meadow, shape, clear, rng)

    # Dry, trodden grass along the road.
    worn = np.clip(1 - clear / (26 * SCALE * (0.5 + noise(rng, shape, 120))), 0, 1)[..., None] * (0.12 if smooth else 0.3)
    ground = ground * (1 - worn) + (ground.mean(2, keepdims=True) * np.array([1.25, 1.12, 0.62])) * worn

    if earth:
        road = calmed(material(earth, shape), contrast)
    else:
        grain = rng.standard_normal(shape)
        road = np.array([82, 82, 61]) / 255 * (1 + 0.07 * grain)[..., None]
    ground = ground * (1 - alpha[..., None]) + np.clip(road * gain + lift, 0, 1) * alpha[..., None]

    if smooth:
        plant(ground, parts, clear, rng)
        return Image.fromarray((np.clip(ground, 0, 1) * 255 + 0.5).astype(np.uint8))

    # A few tufts hang over the rim, in the color of the grass around them.
    tint = ground[clear > 30 * SCALE].mean(0) / meadow.color * 1.1
    rim = np.argwhere((clear > 1) & (clear < 4))
    slope_y, slope_x = np.gradient(ndimage.gaussian_filter(clear, 3))
    patchy = noise(rng, shape, 110)
    for y, x in rim[rng.permutation(len(rim))[: len(rim) // 260]]:
        if patchy[y, x] < 0.55:
            continue
        toward = np.arctan2(-slope_y[y, x], -slope_x[y, x])
        meadow.tuft(ground, x + np.cos(toward) * -6, y + np.sin(toward) * -6, int(rng.integers(4, 8)), tint, (toward - 1.1, toward + 1.1))

    # A painted meadow has its own flowers and stones.
    if grass:
        return Image.fromarray((np.clip(ground, 0, 1) * 255 + 0.5).astype(np.uint8))
    details = read(parts / "details.png")
    plain = np.ones(3)
    for _ in range(46):
        x, y = rng.integers(shape[1]), rng.integers(shape[0])
        middle = abs(x / shape[1] - 0.5) < 0.25 and 0.2 < y / shape[0] < 0.8
        if clear[y, x] < 16 * SCALE or (middle and rng.random() < 0.7):
            continue
        kind = int(rng.choice(8, p=[0.16, 0.16, 0.13, 0.14, 0.14, 0.09, 0.09, 0.09]))
        for _ in range(int(rng.integers(2, 5)) if kind < 3 else 1):
            put(ground, details[:, kind * 64 : kind * 64 + 64], x + rng.normal(0, 26), y + rng.normal(0, 22), plain)
    return Image.fromarray((np.clip(ground, 0, 1) * 255 + 0.5).astype(np.uint8))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("level")
    parser.add_argument("out", type=Path)
    parser.add_argument("--grass", type=Path)
    parser.add_argument("--earth", type=Path)
    parser.add_argument("--smooth", action="store_true", help="a smooth lawn with round tufts, in the look of the cats")
    parser.add_argument("--contrast", type=float, default=0.7, help="of the fine parts of painted materials, 1 leaves them as painted")
    parser.add_argument("--parts", type=Path, default=ROOT / "tools/ground/parts")
    parser.add_argument("--size", type=int, nargs=2, default=(1664, 768), help="in pixels of the game")
    parser.add_argument("--seed", type=int, default=3)
    args = parser.parse_args()
    args.out.parent.mkdir(parents=True, exist_ok=True)
    picture = build(args.level, args.parts, tuple(args.size), args.grass, args.earth, args.seed, args.contrast, args.smooth)
    picture.save(args.out)
    print(f"{args.out} {picture.size}")


if __name__ == "__main__":
    main()
