"""Makes the scenery of a level, such as flower beds and pumpkins, as tiles to paint with in the editor.

    python tools/ground/scenery.py garden                     # writes garden.png and garden.tres to assets/ground/
    python tools/ground/scenery.py farm captures/ground/try   # to try something out

Affinity draws the things (`tools/affinity/scenery_garden.js`, `scenery_farm.js`), and their pictures lie in `parts/`. This script
gives them what ties them to the ground around them: a fine grain as the road has it, blades of the same grass over their foot,
and straw from the same blades on everything that is made of it. Tall grass and the sheaf consist of blades alone.
`scenery.json` says which cells of a sheet each thing has, whether it is solid, so no cat can stand there, and how the grass grows
over it: `around` something flat, or mostly in `front` of something that stands. It takes a few seconds.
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


def grass_over(ground: np.ndarray, meadow: Meadow, rng: np.random.Generator, grows: str) -> None:
    """Grass rooted just outside a thing, with its tips over the edge, as along the road. In `front` most of it grows below the
    thing, since that hides the grass behind it."""
    # Gaps between petals are no edges, and thin things such as a handle lie on top of the grass.
    solid = ndimage.binary_opening(ndimage.binary_closing(np.pad(ground[..., 3] > 0.93, 20), iterations=9), iterations=8)[20:-20, 20:-20]
    room, out_x, out_y = outline(solid)
    places = np.argwhere((room > 0.5) & (room < 9))
    length = ((room > 0) & (room <= 1)).sum() / SCALE
    count = int(length * (1.25 if grows == "around" else 1.4))
    for y, x in sorted(places[rng.integers(0, len(places), count)].tolist()):
        u, v = out_x[y, x], out_y[y, x]
        if grows == "front" and rng.random() > np.clip(0.42 + 0.9 * v, 0.06, 1):
            continue
        for size in range(int(rng.integers(0, 3)), -1, -1):
            way = np.arctan2(-v, -u) + rng.normal(0, 0.75)
            reach = meadow.sizes[size][0].picture.shape[1]
            tip_x, tip_y = (int(np.clip(n, 0, limit - 1)) for n, limit in ((x + np.cos(way) * reach, room.shape[1]), (y + np.sin(way) * reach, room.shape[0])))
            if room[tip_y, tip_x] > -rng.uniform(3, 10):
                plant(ground, meadow, x, y, way, size, rng.uniform(0.84, 1.18))
                break


def straw_on(shape: np.ndarray, meadow: Meadow, rng: np.random.Generator, lies: str) -> np.ndarray:
    """Covers a gray shape with straw and keeps its light and shade. It lies `along` a bale, `round` a hat or in a `heap`."""
    h, w = shape.shape[:2]
    solid = shape[..., 3] > 0.5
    straw = np.ones((h, w, 4), np.float32) * np.array([0.50, 0.36, 0.13, 1], np.float32)
    places = np.argwhere(ndimage.binary_dilation(solid, iterations=10))
    middle = np.argwhere(solid).mean(0)
    for y, x in places[rng.integers(0, len(places), len(places) // 26)]:
        way = {"along": rng.integers(2) * np.pi + rng.normal(0, 0.16), "heap": rng.uniform(0, 2 * np.pi),
               "round": np.arctan2(y - middle[0], x - middle[1]) + np.pi * (0.5 + rng.integers(2)) + rng.normal(0, 0.16)}[lies]
        plant(straw, meadow, x, y, way, int(rng.integers(1, 4)), rng.uniform(0.82, 1.22))
    covered = multiplied(np.dstack([np.clip(straw[..., :3] * shape[..., :3] / GRAY * 1.1, 0, 1), shape[..., 3]]))
    # Single straws stick out.
    room, out_x, out_y = outline(solid)
    rim = np.argwhere((room < -3) & (room > -9))
    for y, x in rim[rng.integers(0, len(rim), int(((room > 0) & (room <= 1)).sum() / (30 if lies == "round" else 9)))]:
        plant(covered, meadow, x, y, np.arctan2(out_y[y, x], out_x[y, x]) + rng.normal(0, 0.7), int(rng.integers(0, 2)), rng.uniform(0.95, 1.25))
    return covered


def shadowed(piece: np.ndarray, soft: float = 8.0) -> np.ndarray:
    """The picture with a shadow around it, like the outer shadow of the drawings."""
    ground = np.zeros_like(piece)
    ground[..., 3] = np.clip(ndimage.gaussian_filter(piece[..., 3], soft) * 0.75, 0, 0.6)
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
    shape = layers[""].shape
    sheet = np.zeros(shape, np.float32)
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
        if "grass" in thing:
            grass_over(picture, meadow, rng, thing["grass"])
        sheet[part] = picture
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
texture_region_size = Vector2i({TILE}, {TILE})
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
