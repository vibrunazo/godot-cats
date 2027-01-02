"""Makes what the game puts the ground of a meadow level together from: one picture of the grass, which all such levels share,
the road as tiles, and single blades. `scenes/maps/RoadGround.gd` lays the tiles where `TileRoad` has the road and plants
the blades along its edge when a level opens, so a level with another road needs no picture of its own.

    python tools/ground/build.py                          # writes assets/ground/, which the levels show
    python tools/ground/build.py captures/ground/try      # to try something out

It takes about half a minute. The road keeps the shading of the road tiles in `terrain.afdesign`: a sunken bevel and a soft inner
shadow. Affinity exports the tiles once filled with black and once with white (`tools/affinity/ground_parts.js`), and since
every layer effect changes a color in a straight line, those two give the shading for any material:
`color * (white - black) + black`.
The blades come from `blades.py`, the details from `ground_details.js`, all as PNGs in `parts/`.
`paint/` has a meadow and an earth painted by Nano Banana. They are not used, since they looked like another game.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import NamedTuple

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT: Path = Path(__file__).resolve().parent.parent.parent
CELL: int = 128
## Pixels per pixel of the game, while working and in the finished meadow. The `Ground` node in Map.tscn undoes the second.
SCALE: int = 2
FINISHED: float = 1.5
## The size of a level that fits the screen, in pixels of the game.
LEVEL: tuple[int, int] = (1664, 768)
## Ground around the level: a little at the left and the top for when the camera shakes, and at the right and below what wide
## phones and tablets show beside the level. Longer screens and higher levels see it mirrored.
BEFORE: int = 32
RIGHT: int = 320
BELOW: int = 640
## The part of the tile sheet that has the road, in cells.
ROAD_FROM: tuple[int, int] = (0, 2)
ROAD_SIZE: tuple[int, int] = (3, 4)
## Pixels around each road tile that repeat its border, so no neighbor shows through when the game scales it.
MARGIN: int = 4
## How far the bare foot of the grass reaches from the road, in pixels of the game. It hides the blades of the meadow that the
## road cuts off, and the game plants new ones on it.
FOOT: float = 10.0
## Pixels per pixel of the game for the single blades, which the game draws up to 1.45 times as large as the usual one.
BLADES: float = 3.0


class Look(NamedTuple):
    """What a ground is made of. The blades are painted green; `grass` says what fresh, deep and dry green turn into."""
    grass: tuple[tuple[float, float, float], tuple[float, float, float], tuple[float, float, float]] | None
    road: tuple[float, float, float]
    ## Some blades stay greener than the others, up to this share of the way.
    greener: float = 0.0
    details: str = "details.png"
    ## More blades with a `.json` like that of the blades, drawn in their own colors.
    more: str | None = None
    ## Without the curved blades, as wheat has straight stalks. They are the first half of the blades.
    straight: bool = False
    ## How much warmer the dust of the road makes the blades beside it. It would turn gold into orange.
    dust: float = 0.35


## The greens of `surface()` in blades.py.
GREENS: np.ndarray = np.array([[0.27, 0.55, 0.17], [0.13, 0.36, 0.11], [0.66, 0.62, 0.30]])
LOOKS: dict[str, Look] = {
    "meadow": Look(None, (82, 82, 61)),
    "field": Look(((0.97, 0.90, 0.66), (0.66, 0.60, 0.38), (1.0, 0.97, 0.83)), (98, 76, 54), 0.25, "details_field.png", "ears", True, 0.0),
    "field_gold": Look(((0.93, 0.78, 0.40), (0.58, 0.44, 0.18), (0.98, 0.90, 0.62)), (98, 76, 54), 0.25, "details_field.png", "ears", True, 0.0),
}


def dye(look: Look, share: float = 1.0) -> np.ndarray:
    """What turns the greens into the colors of this ground. As it is a matrix, light and shade on a blade stay as they are."""
    if look.grass is None:
        return np.eye(3)
    full = np.linalg.solve(GREENS, np.array(look.grass))
    return np.eye(3) + (full - np.eye(3)) * share


def drawn_blades(parts: Path, look: Look) -> list[tuple[Image.Image, dict[str, float]]]:
    """Every blade in the colors of this ground, four times as large as in the design, with its root, direction and length."""
    rng, found = np.random.default_rng(11), []
    for name in ("blades", look.more):
        if name is None:
            continue
        sheet = np.asarray(Image.open(parts / f"{name}.png").convert("RGBA"), np.float32) / 255
        facts = json.loads((parts / f"{name}.json").read_text(encoding="utf8"))
        across = sheet.shape[1] // Meadow.CELL
        for i, f in enumerate(facts):
            if name == "blades" and look.straight and i < len(facts) // 2:
                continue
            y, x = i // across * Meadow.CELL, i % across * Meadow.CELL
            cell = sheet[y : y + Meadow.CELL, x : x + Meadow.CELL]
            if name == "blades" and look.grass is not None:
                color = np.clip(cell[..., :3] @ dye(look, 1 - look.greener * rng.random() ** 2), 0, 1)
                cell = np.dstack([color, cell[..., 3]])
            found.append((Image.fromarray((cell * 255 + 0.5).astype(np.uint8)), f))
    return found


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

    def __init__(self, drawn: list[tuple[Image.Image, dict[str, float]]], rng: np.random.Generator, short: float) -> None:
        """`short` is the size of the usual blade, 1 is that of the design."""
        self.rng, self.short = rng, short
        self.ways = np.array([f["way"] for _, f in drawn])
        self.sizes: list[list[Blade]] = []
        for size in self.SIZES:
            # The sheet is four times as large as the design.
            k, row = size * short * SCALE / 4, []
            for picture, f in drawn:
                small = picture.resize((round(self.CELL * k),) * 2, Image.LANCZOS)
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


def grow(ground: np.ndarray, meadow: Meadow, sun: np.ndarray, lush: np.ndarray, rng: np.random.Generator) -> None:
    """A meadow from single blades: short ones everywhere and tufts where it grows well. `RoadGround.gd` does the same along
    the road, so numbers that change here may have to change there."""
    h, w = ground.shape[:2]
    lean = noise(rng, (h, w), 500) * 2 * np.pi
    warm = np.array([1.14, 1.0, 0.86])
    # Short blades cover less, so there are more of them, and everything about a tuft is closer together.
    short = meadow.short
    places = h * w / short**2

    def tint(x: int, y: int) -> np.ndarray:
        return 1 + (warm - 1) * sun[y, x] * 0.5

    for _ in range(int(places / 300)):
        x, y = int(rng.integers(w)), int(rng.integers(h))
        blade = meadow.pick(lean[y, x] + rng.normal(0, 0.9), int(rng.integers(2)))
        meadow.plant(ground, x, y, blade, tint(x, y) * rng.uniform(0.78, 1.06), 0.5 + 0.3 * sun[y, x])
    tufts: list[tuple[int, int, float]] = []
    for _ in range(int(places / 2300)):
        x, y = int(rng.integers(w)), int(rng.integers(h))
        if rng.random() < lush[y, x] ** 2.4:
            tufts.append((x, y, lush[y, x]))
    for x, y, rich in sorted(tufts, key=lambda place: place[1]):
        count = int(rng.integers(6, 11) + 5 * rich)
        for i in range(count):
            blade = meadow.pick(rng.uniform(0, 2 * np.pi), int(rng.integers(0, 3)) + (rich > 0.6))
            light = 0.86 + 0.34 * (i + 1) / count
            meadow.plant(ground, x + rng.normal(0, 3 * short), y + rng.normal(0, 2.5 * short), blade, tint(x, y) * light, 0.92)


def weather(rng: np.random.Generator) -> tuple[np.ndarray, np.ndarray]:
    """Where the meadow is sunny and where it grows well, from 0 to 1."""
    shape = ((BEFORE + LEVEL[1] + BELOW) * SCALE, (BEFORE + LEVEL[0] + RIGHT) * SCALE)
    return noise(rng, shape, 620), noise(rng, shape, 380) * 0.65 + noise(rng, shape, 150) * 0.35


def build_meadow(look: Look, drawn: list[tuple[Image.Image, dict[str, float]]], sun: np.ndarray, lush: np.ndarray, rng: np.random.Generator, short: float) -> Image.Image:
    shape = sun.shape
    # What shows between the blades: the shade at the foot of the grass.
    grain = ndimage.gaussian_filter(rng.standard_normal(shape), 1.1)
    ground = (np.array([0.17, 0.40, 0.125]) + np.array([0.07, 0.10, 0.03]) * noise(rng, shape, 620)[..., None]) * (1 + 0.06 * grain / grain.std())[..., None]
    ground = ground @ dye(look)
    grow(ground, Meadow(drawn, rng, short), sun, lush, rng)
    picture = Image.fromarray((np.clip(ground, 0, 1) * 255 + 0.5).astype(np.uint8))
    size = (round(shape[1] * FINISHED / SCALE), round(shape[0] * FINISHED / SCALE))
    return picture.resize(size, Image.LANCZOS)


class RoadTile(NamedTuple):
    ## Where it is in the sheet of `TileRoad`.
    place: tuple[int, int]
    ## The distance to the road for every 2 pixels of the game, below zero on it: 128 + 4 * pixels of the game.
    room: np.ndarray
    ## Places along the edge: x, y, and the way to the road as x and y.
    edge: np.ndarray
    ## How long the edge is, in pixels of the game.
    length: float


def build_road(parts: Path, look: Look, rng: np.random.Generator) -> tuple[Image.Image, list[RoadTile]]:
    """The road tiles with the bare foot of the grass around them, and what the game has to know about their edges."""
    black, white = read(parts / "road_black.png"), read(parts / "road_white.png")
    tile, around = CELL * SCALE, CELL * SCALE + 2 * MARGIN
    sheet = np.zeros((ROAD_SIZE[1] * around, ROAD_SIZE[0] * around, 4), np.float32)
    tiles: list[RoadTile] = []
    for down in range(ROAD_SIZE[1]):
        for across in range(ROAD_SIZE[0]):
            x, y = (ROAD_FROM[0] + across) * tile, (ROAD_FROM[1] + down) * tile
            b, w = black[y : y + tile, x : x + tile], white[y : y + tile, x : x + tile]
            inside = b[..., 3] > 0.99
            if not inside.any():
                continue
            # The road goes on beyond the tile, so its end there is no edge.
            wide = np.pad(inside, 64, mode="edge")
            room = (ndimage.distance_transform_edt(~wide) - ndimage.distance_transform_edt(wide))[64:-64, 64:-64]
            road = np.clip(np.array(look.road) / 255 * (1 + 0.07 * rng.standard_normal((tile, tile)))[..., None] * (w[..., :3] - b[..., :3]) + b[..., :3], 0, 1)
            alpha = b[..., 3:]
            foot = np.array([0.243, 0.404, 0.147]) @ dye(look) * (1 + 0.06 * ndimage.gaussian_filter(rng.standard_normal((tile, tile)), 1.1) * 3.9)[..., None]
            covers = (1 - alpha) * np.clip((FOOT * SCALE - room) / (0.6 * FOOT * SCALE), 0, 1)[..., None]
            total = alpha + covers
            # Empty pixels keep the color of the grass, so they leave no dark rim when the picture is scaled.
            color = np.where(total > 0, (road * alpha + foot * covers) / np.maximum(total, 1e-6), foot)
            picture = np.pad(np.concatenate([color, total], 2), ((MARGIN, MARGIN), (MARGIN, MARGIN), (0, 0)), mode="edge")
            sheet[down * around : (down + 1) * around, across * around : (across + 1) * around] = picture
            slope_y, slope_x = np.gradient(ndimage.gaussian_filter(room, 4, mode="nearest"))
            rim = np.argwhere((room > 1) & (room < 4))
            rim = rim[rng.permutation(len(rim))[:500]]
            steep = np.hypot(slope_x, slope_y)[rim[:, 0], rim[:, 1]]
            ways = [-slope[rim[:, 0], rim[:, 1]] / np.maximum(steep, 1e-6) for slope in (slope_x, slope_y)]
            edge = np.stack([(rim[:, 1] + 0.5) / SCALE, (rim[:, 0] + 0.5) / SCALE, *ways], 1)
            # The rim is two to three pixels wide, which is what one band of distances of width 1 tells apart.
            length = float(((room > 1) & (room <= 2)).sum()) / SCALE
            tiles.append(RoadTile((ROAD_FROM[0] + across, ROAD_FROM[1] + down), np.clip(128 + 4 * room[2::4, 2::4] / SCALE, 0, 255).astype(np.uint8), edge, length))
    return Image.fromarray((np.clip(sheet, 0, 1) * 255 + 0.5).astype(np.uint8)), tiles


def build_blades(parts: Path, look: Look, drawn: list[tuple[Image.Image, dict[str, float]]], short: float) -> tuple[Image.Image, np.ndarray, np.ndarray, np.ndarray]:
    """All blades and details closely packed in one picture. For each: its place in the picture (x, y, width, height), its top
    left corner from its root and its size, and for blades also their middle and their tip from the root, in pixels of the game.
    The last array has the eight blades nearest to each of 64 directions."""
    k = short * BLADES / 4
    pieces: list[tuple[Image.Image, list[float]]] = []
    for picture, f in drawn:
        small = picture.resize((round(Meadow.CELL * k),) * 2, Image.LANCZOS)
        left, top, right, bottom = small.getchannel("A").point(lambda a: 255 if a > 4 else 0).getbbox()
        root, game = (f["x"] * k, f["y"] * k), 1 / BLADES
        reach = f["length"] * short / 4
        pieces.append((small.crop((left, top, right, bottom)), [
            (left - root[0]) * game, (top - root[1]) * game, (right - left) * game, (bottom - top) * game,
            (f["middle_x"] - f["x"]) * short / 4, (f["middle_y"] - f["y"]) * short / 4, np.cos(f["way"]) * reach, np.sin(f["way"]) * reach]))
    details = Image.open(parts / look.details).convert("RGBA")
    for i in range(details.width // 64):
        pieces.append((details.crop((i * 64, 0, i * 64 + 64, 64)), [-16.0, -16.0, 32.0, 32.0, 0.0, 0.0, 0.0, 0.0]))
    sheet, rows = Image.new("RGBA", (512, 2048), (*(np.array([0.235, 0.47, 0.157]) @ dye(look) * 255).astype(int).tolist(), 0)), np.zeros((len(pieces), 12))
    x = y = high = 2
    for i in sorted(range(len(pieces)), key=lambda n: -pieces[n][0].height):
        picture, where = pieces[i]
        if x + picture.width + 2 > sheet.width:
            x, y, high = 2, y + high + 2, 0
        sheet.paste(picture, (x, y))
        rows[i] = [x, y, picture.width, picture.height, *where]
        x, high = x + picture.width + 2, max(high, picture.height)
    sheet = sheet.crop((0, 0, sheet.width, (y + high + 2 + 3) // 4 * 4))
    rows[:, :4] /= [sheet.width, sheet.height, sheet.width, sheet.height]
    ways = np.array([f["way"] for _, f in drawn])
    off = np.abs((ways[None] - np.arange(64)[:, None] * 2 * np.pi / 64 + np.pi) % (2 * np.pi) - np.pi)
    return sheet, rows[: len(drawn)], rows[len(drawn) :], np.argsort(off, 1)[:, :8]


def file_of(name: str, part: str) -> str:
    """The name of a picture of the road or the blades: those of the meadow came first and have no other name in front."""
    return f"{part}.png" if name == "meadow" else f"{name}_{part}.png"


def write_kit(path: Path, name: str, look: Look, tiles: list[RoadTile], blades: np.ndarray, details: np.ndarray, nearest: np.ndarray, sun: np.ndarray, lush: np.ndarray) -> None:
    """The numbers for the game, as a `GroundKit`."""
    sun, lush = (field[16 * SCALE :: 32 * SCALE, 16 * SCALE :: 32 * SCALE].round(3) for field in (sun, lush))

    def numbers(kind: str, values: np.ndarray) -> str:
        return f"{kind}({', '.join(f'{v:.5g}' for v in np.asarray(values).ravel())})"

    places = ", ".join(f"Vector2i{t.place}" for t in tiles)
    path.write_text(
        f"""[gd_resource type="Resource" script_class="GroundKit" format=3]

[ext_resource type="Script" path="res://scripts/GroundKit.gd" id="1"]
[ext_resource type="Texture2D" path="res://assets/ground/{file_of(name, "road")}" id="2"]
[ext_resource type="Texture2D" path="res://assets/ground/{file_of(name, "blades")}" id="3"]

[resource]
script = ExtResource("1")
road = ExtResource("2")
plants = ExtResource("3")
road_margin = {MARGIN}
road_from = Vector2i{ROAD_FROM}
places = Array[Vector2i]([{places}])
rooms = Array[PackedByteArray]([{", ".join(numbers("PackedByteArray", t.room) for t in tiles)}])
edges = Array[PackedFloat32Array]([{", ".join(numbers("PackedFloat32Array", t.edge) for t in tiles)}])
lengths = {numbers("PackedFloat32Array", np.array([t.length for t in tiles]))}
blades = {numbers("PackedFloat32Array", blades)}
details = {numbers("PackedFloat32Array", details)}
nearest = {numbers("PackedInt32Array", nearest)}
sun = {numbers("PackedFloat32Array", sun)}
lush = {numbers("PackedFloat32Array", lush)}
meadow_size = Vector2i({sun.shape[1]}, {sun.shape[0]})
dust = {look.dust}
""", encoding="utf8", newline="\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("out", type=Path, nargs="?", default=ROOT / "assets/ground")
    parser.add_argument("--look", choices=list(LOOKS), default="meadow", help="which ground to make")
    parser.add_argument("--parts", type=Path, default=ROOT / "tools/ground/parts")
    parser.add_argument("--short", type=float, default=0.25, help="length of the blades, 1 is that of the design")
    parser.add_argument("--seed", type=int, default=3)
    parser.add_argument("--keep-meadow", action="store_true", help="leave the picture of the meadow as it is, which saves most of the time")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    look, name = LOOKS[args.look], args.look
    drawn = drawn_blades(args.parts, look)
    rng = np.random.default_rng(args.seed)
    sun, lush = weather(rng)
    if not args.keep_meadow:
        build_meadow(look, drawn, sun, lush, rng, args.short).save(args.out / f"{name}.jpg", quality=90)
    road, tiles = build_road(args.parts, look, np.random.default_rng(args.seed + 1))
    road.save(args.out / file_of(name, "road"), optimize=True)
    plants, blades, details, nearest = build_blades(args.parts, look, drawn, args.short)
    plants.save(args.out / file_of(name, "blades"), optimize=True)
    write_kit(args.out / f"{name}.tres", name, look, tiles, blades, details, nearest, sun, lush)
    print(f"{len(tiles)} road tiles, {len(blades)} blades on {plants.size}")
    for file in sorted(args.out.iterdir()):
        if file.suffix in (".jpg", ".png", ".tres"):
            print(f"{file} {file.stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
