"""Makes the scenery of a level, such as flower beds and pumpkins, as tiles to paint with in the editor.

    python tools/ground/scenery.py garden                     # writes garden.png and garden.tres to assets/ground/
    python tools/ground/scenery.py farm captures/ground/try   # to try something out

Affinity draws the things (`tools/affinity/scenery_garden.js`, `scenery_farm.js`), and their pictures lie in `parts/`. This script
gives them what ties them to the ground around them: a fine grain as the road has it, the long shadow that the user's scratching
posts throw to the right behind them, blades of the same grass over their foot, and straw from the same blades on everything that is made of it. Tall grass and the sheaf consist of blades alone.
`scenery.json` says which cells of a sheet each thing has, whether it is solid, so no cat can stand there, and how the grass grows
over it: `around` something flat, or mostly in `front` of something that stands. `low` is the height of something flat in pixels
of the drawing, which gets a short shadow, and `deep` how far up its picture grass may grow in front. It takes a few seconds.
The light comes from the top left in all of them, so flipping or turning a tile in the editor makes it look wrong.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image
from scipy import ndimage

from build import CELL, LOOKS, ROOT, SCALE, Meadow, drawn_blades, read

TILE: int = CELL * SCALE
## Room around each thing in the finished picture, so its shadow and the grass at its foot may reach out of its cells.
ROOM: int = 48
## How far a shadow leans to the right and how long it is, both for each pixel of height, as on the scratching posts.
LEAN: float = 0.45
LONG: float = 0.5
## What the drawings fill straw with, on average, before this script covers it.
GRAY: float = 0.68


def over(ground: np.ndarray, piece: np.ndarray) -> None:
    """Lays a picture on another of the same size. Both are multiplied by their alpha."""
    ground[:] = ground * (1 - piece[..., 3:]) + piece


def multiplied(picture: np.ndarray) -> np.ndarray:
    return np.dstack([picture[..., :3] * picture[..., 3:], picture[..., 3]])


def plant(ground: np.ndarray, meadow: Meadow, x: float, y: float, way: float, size: int, light: float) -> None:
    """Plants a blade on a picture that is multiplied by its alpha."""
    blade = meadow.pick(way, size)
    h, w = blade.picture.shape[:2]
    left, top = round(x - blade.root[0]), round(y - blade.root[1])
    a, b, c, d = max(left, 0), max(top, 0), min(left + w, ground.shape[1]), min(top + h, ground.shape[0])
    if c <= a or d <= b:
        return
    cut = blade.picture[b - top : d - top, a - left : c - left]
    piece = multiplied(np.dstack([np.minimum(cut[..., :3] * light, 1), cut[..., 3]]))
    ground[b:d, a:c] = ground[b:d, a:c] * (1 - piece[..., 3:]) + piece


def outline(solid: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """How far each pixel is from a shape, below zero in it, and the way out of it as x and y."""
    room = ndimage.distance_transform_edt(~solid) - ndimage.distance_transform_edt(solid)
    down, across = np.gradient(ndimage.gaussian_filter(room, 4))
    steep = np.maximum(np.hypot(down, across), 1e-6)
    return room, across / steep, down / steep


def grass_over(ground: np.ndarray, meadow: Meadow, rng: np.random.Generator, grows: str, deep: int) -> None:
    """Grass rooted just outside a thing, with its tips over the edge, as along the road. In `front` most of it grows below the
    thing, since that hides the grass behind it, and none higher than `deep` above its lowest place, where it is off the ground."""
    # Gaps between petals are no edges, and thin things such as a handle lie on top of the grass.
    solid = ndimage.binary_opening(ndimage.binary_closing(np.pad(ground[..., 3] > 0.93, 20), iterations=9), iterations=8)[20:-20, 20:-20]
    room, out_x, out_y = outline(solid)
    foot = np.nonzero(solid.any(1))[0][-1]
    places = np.argwhere((room > 0.5) & (room < 9))
    length = ((room > 0) & (room <= 1)).sum() / SCALE
    count = int(length * (1.25 if grows == "around" else 1.4))
    for y, x in sorted(places[rng.integers(0, len(places), count)].tolist()):
        u, v = out_x[y, x], out_y[y, x]
        if grows == "front" and (y < foot - deep or rng.random() > np.clip(0.42 + 0.9 * v, 0.06, 1)):
            continue
        for size in range(int(rng.integers(0, 3)), -1, -1):
            way = np.arctan2(-v, -u) + rng.normal(0, 0.75)
            reach = meadow.sizes[size][0].picture.shape[1]
            tip_x, tip_y = (int(np.clip(n, 0, limit - 1)) for n, limit in ((x + np.cos(way) * reach, room.shape[1]), (y + np.sin(way) * reach, room.shape[0])))
            if room[tip_y, tip_x] > -rng.uniform(3, 10):
                plant(ground, meadow, x, y, way, size, rng.uniform(0.84, 1.18))
                break


def straw_on(shape: np.ndarray, meadow: Meadow, rng: np.random.Generator, lies: str) -> np.ndarray:
    """Covers a gray shape with straw and keeps its light and shade. It lies `along` a bale, in a `heap`, or `round` a hat,
    where smaller pieces elsewhere, such as at the cuffs, point away from it."""
    h, w = shape.shape[:2]
    solid = shape[..., 3] > 0.5
    straw = np.ones((h, w, 4), np.float32) * np.array([0.50, 0.36, 0.13, 1], np.float32)
    places = np.argwhere(ndimage.binary_dilation(solid, iterations=10))
    parts, count = ndimage.label(ndimage.binary_dilation(solid, iterations=10))
    hat = 1 + int(np.argmax(ndimage.sum_labels(solid, parts, range(1, count + 1))))
    middle = np.argwhere(solid & (parts == hat)).mean(0)
    for y, x in places[rng.integers(0, len(places), len(places) // 26)]:
        way = {"along": rng.integers(2) * np.pi + rng.normal(0, 0.16), "heap": rng.uniform(0, 2 * np.pi),
               "round": np.arctan2(y - middle[0], x - middle[1]) + (np.pi * (0.5 + rng.integers(2)) if parts[y, x] == hat else 0) + rng.normal(0, 0.16)}[lies]
        plant(straw, meadow, x, y, way, int(rng.integers(1, 4)), rng.uniform(0.82, 1.22))
    covered = multiplied(np.dstack([np.clip(straw[..., :3] * (shape[..., :3] / GRAY) ** 1.35 * 1.1, 0, 1), shape[..., 3]]))
    # Single straws stick out.
    room, out_x, out_y = outline(solid)
    rim = np.argwhere((room < -3) & (room > -9))
    for y, x in rim[rng.integers(0, len(rim), int(((room > 0) & (room <= 1)).sum() / (70 if lies == "round" else 9)))]:
        plant(covered, meadow, x, y, np.arctan2(out_y[y, x], out_x[y, x]) + rng.normal(0, 0.7), int(rng.integers(0, 2)), rng.uniform(0.95, 1.25))
    return covered


def shadowed(piece: np.ndarray, soft: float = 8.0) -> np.ndarray:
    """The picture with a shadow around it, like the outer shadow of the drawings."""
    ground = np.zeros_like(piece)
    ground[..., 3] = np.clip(ndimage.gaussian_filter(piece[..., 3], soft) * 0.75, 0, 0.6)
    over(ground, piece)
    return ground


def cast(piece: np.ndarray, low: int) -> np.ndarray:
    """The shadow that the light from the top left throws to the right behind a thing. Each part of it that stands by itself,
    such as a toadstool, throws its own from its foot."""
    shade = np.zeros(piece.shape[:2], np.float32)
    solid = ndimage.binary_closing(piece[..., 3] > 0.5, iterations=3)
    if low:
        for shift in range(0, int(low * LEAN * 1.6) + 1, 2):
            shade = np.maximum(shade, ndimage.shift(solid.astype(np.float32), (0, shift), order=0))
    else:
        parts, count = ndimage.label(solid)
        for i in range(1, count + 1):
            part = parts == i
            if part.sum() < 300:
                continue
            foot = np.nonzero(part.any(1))[0][-1] - 6
            lean = [[1 / LONG, 0], [LEAN / LONG, 1]]
            shade = np.maximum(shade, ndimage.affine_transform(part.astype(np.float32), lean, (foot - foot / LONG, -foot * LEAN / LONG), order=1))
    shade = ndimage.gaussian_filter(shade, 4 if low else 8) * 0.55
    # It ends softly where the picture does.
    edge = np.minimum.outer(*(np.clip(np.minimum(np.arange(n), np.arange(n)[::-1]) / 36, 0, 1) for n in shade.shape))
    ground = np.zeros_like(piece)
    ground[..., 3] = shade * edge
    over(ground, piece)
    return ground


def tuft(blades: list[tuple[Image.Image, dict[str, float]]], rng: np.random.Generator) -> np.ndarray:
    """Tall grass: a few bunches of long blades."""
    picture, meadow = np.zeros((TILE, TILE, 4), np.float32), Meadow(blades, rng, 0.5)
    for x, y, count in sorted([(96, 92, 34), (162, 98, 38), (122, 140, 46), (174, 160, 30), (84, 164, 28)], key=lambda place: place[1]):
        for i in range(count):
            light = 0.62 + 0.62 * (i + 1) / count
            plant(picture, meadow, x + rng.normal(0, 4), y + rng.normal(0, 3), rng.uniform(0, 2 * np.pi), int(rng.integers(0, 4)), light)
    return shadowed(picture, 6)


def sheaf(blades: list[tuple[Image.Image, dict[str, float]]], ears: list[tuple[Image.Image, dict[str, float]]], rng: np.random.Generator) -> np.ndarray:
    """A sheaf of wheat: stalks that spread below its band and ears that fan out above it."""
    picture = np.zeros((TILE, TILE, 4), np.float32)
    stalks, heads = Meadow(blades, rng, 0.72), Meadow(ears, rng, 0.7)
    for i in range(60):
        plant(picture, stalks, 128 + rng.normal(0, 8), 180, np.pi / 2 + rng.normal(0, 0.3), int(rng.integers(0, 2)), 0.68 + 0.45 * i / 60)
    for i in range(70):
        plant(picture, stalks, 128 + rng.normal(0, 8), 190, -np.pi / 2 + rng.normal(0, 0.28), int(rng.integers(0, 4)), 0.68 + 0.4 * i / 70)
    for row, (reach, count, size) in enumerate(((52, 9, 1), (38, 8, 1), (22, 7, 0), (6, 5, 0))):
        for i in range(count):
            way = -np.pi / 2 + (i / (count - 1) - 0.5) * (1.5 - row * 0.12) + rng.normal(0, 0.05)
            plant(picture, heads, 128 + np.cos(way) * reach, 180 + np.sin(way) * reach, way, size, 0.9 + 0.08 * row + rng.uniform(-0.04, 0.04))
    return shadowed(picture)


def build(name: str, parts: Path, out: Path, seed: int) -> None:
    facts: dict[str, Any] = json.loads((ROOT / "tools/ground/scenery.json").read_text(encoding="utf8"))[name]
    look, rng = LOOKS[facts["look"]], np.random.default_rng(seed)
    drawn = drawn_blades(parts, look)
    ears = drawn[-32:] if look.more else []
    blades = drawn[: len(drawn) - len(ears)]
    meadow = Meadow(blades, rng, 0.25)
    layers: dict[str, np.ndarray] = {}
    for sheet in facts["sheets"]:
        for layer in ("", "_straw", "_top"):
            path = parts / f"scenery_{sheet}{layer}.png"
            if path.exists():
                piece = read(path)
                layers[layer] = np.maximum(layers[layer], piece) if layer in layers else piece
    # Two sheets never fill the same cell, and an empty pixel is zero, so the larger value is the drawn one.
    rows, columns = (n // TILE for n in layers[""].shape[:2])
    region = TILE + 2 * ROOM
    sheet = np.zeros((rows * region, columns * region, 4), np.float32)
    for thing in facts["things"].values():
        (column, row), (wide, high) = thing["cell"], thing.get("size", [1, 1])
        part = np.s_[row * TILE : (row + high) * TILE, column * TILE : (column + wide) * TILE]
        picture = multiplied(layers[""][part])
        if thing.get("made") == "tuft":
            picture = tuft(blades, rng)
        if thing.get("made") == "sheaf":
            picture = sheaf(blades, ears, rng)
        if "straw" in thing:
            over(picture, straw_on(layers["_straw"][part], meadow, rng, thing["straw"]))
        if "_top" in layers:
            over(picture, multiplied(layers["_top"][part]))
        # A grain as on the road and broader blotches, so no surface is as smooth as plastic. Water and enamel get less.
        rough = thing.get("rough", 1.0)
        size = picture.shape[:2]
        fine, broad = (ndimage.gaussian_filter(rng.standard_normal(size), soft) for soft in (1.0, 5.0))
        picture[..., :3] = np.minimum(picture[..., :3] * (1 + rough * (0.045 * fine / fine.std() + 0.025 * broad / broad.std()))[..., None], picture[..., 3:])
        # A thing of several cells lies in the middle of as many regions of the finished picture.
        picture = np.pad(picture, ((high * ROOM, high * ROOM), (wide * ROOM, wide * ROOM), (0, 0)))
        picture = cast(picture, thing.get("low", 0))
        if "grass" in thing:
            grass_over(picture, meadow, rng, thing["grass"], thing.get("deep", 34))
        sheet[row * region : (row + high) * region, column * region : (column + wide) * region] = picture
    color = np.where(sheet[..., 3:] > 0, sheet[..., :3] / np.maximum(sheet[..., 3:], 1e-6), 0)
    finished = np.clip(np.dstack([color, sheet[..., 3]]), 0, 1)
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray((finished * 255 + 0.5).astype(np.uint8)).save(out / f"{name}.png", optimize=True)
    write_tiles(out / f"{name}.tres", name, facts["things"])
    print(f"{name}: {len(facts['things'])} things, {(out / f'{name}.png').stat().st_size / 1e6:.2f} MB")


def write_tiles(path: Path, name: str, things: dict[str, Any]) -> None:
    """The tile set. A thing of several cells starts at the cell it is painted on and goes on to the right and down."""
    tiles = []
    for thing, facts in things.items():
        cell, (wide, high) = ":".join(map(str, facts["cell"])), facts.get("size", [1, 1])
        if (wide, high) != (1, 1):
            tiles.append(f"{cell}/size_in_atlas = Vector2i({wide}, {high})")
        tiles.append(f"{cell}/0 = 0")
        if (wide, high) != (1, 1):
            tiles.append(f"{cell}/0/texture_origin = Vector2i({-(wide - 1) * TILE // 2}, {-(high - 1) * TILE // 2})")
        tiles.append(f'{cell}/0/custom_data_0 = {str(facts["solid"]).lower()}')
        tiles.append(f'{cell}/0/custom_data_1 = "{thing}"')
    path.write_text(f"""[gd_resource type="TileSet" load_steps=3 format=3]

[ext_resource type="Texture2D" path="res://assets/ground/{name}.png" id="1"]

[sub_resource type="TileSetAtlasSource" id="{name}"]
resource_name = "{name}"
texture = ExtResource("1")
texture_region_size = Vector2i({TILE + 2 * ROOM}, {TILE + 2 * ROOM})
use_texture_padding = false
{chr(10).join(tiles)}

[resource]
tile_size = Vector2i({TILE}, {TILE})
custom_data_layer_0/name = "solid"
custom_data_layer_0/type = 1
custom_data_layer_1/name = "thing"
custom_data_layer_1/type = 4
sources/0 = SubResource("{name}")
""", encoding="utf8", newline="\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("name", choices=list(json.loads((ROOT / "tools/ground/scenery.json").read_text(encoding="utf8"))))
    parser.add_argument("out", type=Path, nargs="?", default=ROOT / "assets/ground")
    parser.add_argument("--parts", type=Path, default=ROOT / "tools/ground/parts")
    parser.add_argument("--seed", type=int, default=5)
    args = parser.parse_args()
    build(args.name, args.parts, args.out, args.seed)


if __name__ == "__main__":
    main()
