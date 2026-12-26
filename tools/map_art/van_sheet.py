"""Puts the renders of van.py on sheets to paint over, and cuts the painted sheets into the parts the game moves.

    python tools/map_art/van_sheet.py guide <renders> [sheet ...] # paint/guide_van_{full,bare}_{a,b,c,d}.png
    python tools/map_art/van_sheet.py cut <renders> <paintings>   # assets/map/van_parts.png and van_hub.png

Sheet a turns from right to away, b from away to left, c and d from left past the viewer back to right. Each shows a
heading of a sheet before it, which tells how far their colors differ.
The painting has to keep every van in place; `cut` prints how well it did.
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SHEETS = {"a": range(-15, 91, 15), "b": range(90, 196, 15), "c": range(195, 301, 15), "d": [*range(240, 331, 15), -15]}
HEADINGS = list(range(-15, 331, 15))
# The last heading taken from each sheet, and the sheet and heading that give a sheet its colors.
LAST = {"a": 90, "b": 195, "c": 225, "d": 330}  # the painting of sheet c got wing mirrors, so it only fills the gap
COLORS_FROM = {"b": ("a", 90), "c": ("b", 195), "d": ("a", -15)}
COLUMNS, ROWS, WIDTH, HEIGHT = 4, 2, 1344 * 2, 756 * 2
# The parts of the first twelve headings are above those of the others, since some phones stop at 4096 pixels.
PARTS, ACROSS = 6, 12
CELL_W, CELL_H = WIDTH // COLUMNS, HEIGHT // ROWS
SCALE = 1.12  # size of a render on the sheet
GREEN = (127, 155, 96)
METER = 520 / 5.2  # pixels of a render
BRIGHTER = 1.08  # the paintings come out a little darker than the map


def load(folder: Path, name: str, heading: int) -> Image.Image:
    return Image.open(folder / f"{name}_{heading:03d}.png").convert("RGBA")


def places(folder: Path, sheet: str) -> dict[int, tuple[int, int]]:
    """Top left corner of each render on the sheet, with the whole van in the middle of its cell."""
    out = {}
    for i, heading in enumerate(SHEETS[sheet]):
        left, top, right, bottom = load(folder, "full", heading).getbbox()
        out[heading] = (round((i % COLUMNS + 0.5) * CELL_W - (left + right) / 2 * SCALE), round((i // COLUMNS + 0.5) * CELL_H - (top + bottom) / 2 * SCALE))
    return out


def guide(folder: Path, sheets: list[str]) -> None:
    for sheet in sheets or SHEETS:
        for name in ("full", "bare"):
            canvas = Image.new("RGBA", (WIDTH, HEIGHT), GREEN)
            for heading, at in places(folder, sheet).items():
                render = load(folder, name, heading)
                size = round(render.width * SCALE)
                shadow = load(folder, "shadow", heading).resize((size, size), Image.LANCZOS)
                shadow.putalpha(shadow.getchannel("A").point(lambda v: v * 0.55))
                for layer in (shadow, render.resize((size, size), Image.LANCZOS)):
                    box = Image.new("RGBA", canvas.size)
                    box.paste(layer, at)
                    canvas = Image.alpha_composite(canvas, box)
            canvas.convert("RGB").resize((WIDTH // 2, HEIGHT // 2), Image.LANCZOS).save(HERE / f"paint/guide_van_{name}_{sheet}.png")


def crop(painting: Image.Image, at: tuple[int, int], shift: tuple[float, float] = (0.0, 0.0)) -> np.ndarray:
    """One van out of a painted sheet, at the size and place of its render."""
    k = painting.width / WIDTH
    left, top = (at[0] + shift[0] * SCALE) * k, (at[1] + shift[1] * SCALE) * k
    side = 520 * SCALE * k
    whole = Image.new("RGB", (painting.width + 400, painting.height + 400), GREEN)
    whole.paste(painting, (200, 200))
    return np.asarray(whole.resize((520, 520), Image.LANCZOS, box=(left + 200, top + 200, left + 200 + side, top + 200 + side))).astype(float)


def drift(paint: np.ndarray, model: Image.Image) -> tuple[float, float]:
    """How far the painting moved a van, in pixels of the render."""
    ground = Image.new("RGBA", model.size, GREEN)
    ground.alpha_composite(model)
    edges = [ndimage.gaussian_gradient_magnitude(np.asarray(im).astype(float)[..., :3].mean(axis=2), 1.5) for im in (Image.fromarray(paint.astype("uint8")), ground)]
    best = max((float((np.roll(edges[0], (-y, -x), (0, 1)) * edges[1]).sum()), x, y) for x in range(-8, 9) for y in range(-8, 9))
    return best[1], best[2]


def spread(colors: np.ndarray, known: np.ndarray, inset: float = 2.5) -> np.ndarray:
    """Colors of the known area, carried outwards from a little inside its rim, so no background shows at the edges."""
    inside = ndimage.distance_transform_edt(known) > inset
    if not inside.any():
        inside = known
    nearest = ndimage.distance_transform_edt(~inside, return_distances=False, return_indices=True)
    return colors[nearest[0], nearest[1]]


def small(colors: np.ndarray, alpha: np.ndarray, size: int = 240) -> Image.Image:
    """Shrinks without letting the color of transparent pixels bleed in."""
    alpha = np.clip(alpha, 0, 1)
    layers = [Image.fromarray((colors[..., i] * alpha).astype("float32")).resize((size, size), Image.LANCZOS) for i in range(3)]
    a = np.clip(np.asarray(Image.fromarray(alpha.astype("float32")).resize((size, size), Image.LANCZOS)), 0, 1)
    rgb = np.stack([np.asarray(layer) for layer in layers], axis=2) / np.maximum(a, 1e-3)[..., None]
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a * 255]).round().astype("uint8"), "RGBA")


def channel(folder: Path, name: str, heading: int) -> np.ndarray:
    return np.asarray(load(folder, name, heading)).astype(float) / 255


def cut(folder: Path, paintings: Path) -> None:
    atlas = Image.new("RGBA", (240 * ACROSS, 240 * PARTS * math.ceil(len(HEADINGS) / ACROSS)))
    found: dict[tuple[str, int], tuple[np.ndarray, np.ndarray]] = {}
    for sheet in SHEETS:
        pictures = {name: Image.open(next(paintings.glob(f"van_{name}_{sheet}.*"))).convert("RGB") for name in ("full", "bare")}
        for heading, at in places(folder, sheet).items():
            views = []
            for name in ("full", "bare"):
                moved = drift(crop(pictures[name], at), load(folder, name, heading))
                views.append(crop(pictures[name], at, moved))
                if max(map(abs, moved)) > 2:
                    print(f"{sheet} {heading:4d} {name}: moved {moved[0]:+d} {moved[1]:+d}")
            found[sheet, heading] = tuple(views)
    # The views that two sheets share tell how to bring all pictures to the colors of the first.
    tint = {("a", 0): np.ones(3)}
    for sheet in SHEETS:
        first, heading = COLORS_FROM.get(sheet, ("a", 90))
        seen = channel(folder, "map", heading)
        solid = (seen[..., 0] > 0.99) & (seen[..., 1:3].max(axis=2) < 0.01)
        wanted = found[first, heading][0][solid].mean(axis=0) * tint[first, 0]
        for i in range(2):
            tint[sheet, i] = wanted / found[sheet, heading][i][solid].mean(axis=0)
    print("colors were off by", {f"{sheet}{i}": value.round(2).tolist() for (sheet, i), value in tint.items()})
    for place, heading in enumerate(HEADINGS):
        sheet = next(name for name, last in LAST.items() if heading <= last)
        full, bare = (np.clip(found[sheet, heading][i] * tint[sheet, i] * BRIGHTER, 0, 255) for i in range(2))
        seen, body = channel(folder, "map", heading), channel(folder, "body", heading)
        outside, inner = body[..., 0] * body[..., 3], body[..., 3] * (1 - body[..., 0])
        cells = [small(np.zeros((520, 520, 3)), channel(folder, "shadow", heading)[..., 3])]
        # Wheels stand in the dark under the body, which reaches up behind it so that no gap opens when the body bounces.
        rows = np.arange(520)[:, None]
        lowest = np.where(body[..., 3] > 0.5, rows, 0).max(axis=0)
        under = ndimage.binary_erosion(body[..., 3] > 0.5, iterations=4) & (rows > lowest - 60)
        dark = np.maximum(ndimage.gaussian_filter(under.astype(float), 0.8), inner)
        wheel_seen = (seen[..., 1] > 0.99) & (seen[..., 0] < 0.01) & (seen[..., 2] < 0.01)
        wheel = channel(folder, "wheels", heading)[..., 3] * ndimage.binary_dilation(wheel_seen, iterations=9)
        # Straight from the front only slivers of tire can be seen, too thin to find their color in the painting.
        thick = ndimage.binary_opening(wheel_seen, iterations=3).any()
        tire = spread(full, wheel_seen) if thick else np.array([38.0, 35.0, 34.0])
        colors = np.array([24.0, 19.0, 17.0]) * (1 - wheel[..., None]) + tire * wheel[..., None]
        cells.append(small(colors, np.maximum(dark, wheel)))
        colors = spread(bare, outside > 0.99)
        whiskers = (outside > 0.02) & ~ndimage.binary_dilation(ndimage.binary_opening(outside > 0.5, iterations=3), iterations=2)
        colors[whiskers] = (52, 36, 26)  # too thin to find their color in the painting
        cells.append(small(colors, outside))
        for name, color in (("tail", (0, 0, 1)), ("ear_left", (1, 1, 0)), ("ear_right", (0, 1, 1))):
            visible = np.abs(seen[..., :3] - color).max(axis=2) < 0.01
            visible &= seen[..., 3] > 0.99
            cells.append(small(spread(full, visible, 2.0), channel(folder, name, heading)[..., 3]))
        for row, cell in enumerate(cells):
            atlas.paste(cell, (place % ACROSS * 240, (place // ACROSS * PARTS + row) * 240))
    atlas.save(ROOT / "assets/map/van_parts.png")
    hub(folder, np.clip(found["a", 0][0] * BRIGHTER, 0, 255))


def hub(folder: Path, paint: np.ndarray) -> None:
    """The hubcap, as round as it is when seen from the side, for spinning. The painting gave it many tiny holes that
    show no spin, so it comes from the model, in the colors of the painting."""
    tilt, radius = math.radians(35), 0.26
    middle = (260 + 1.02 * METER, 260 - ((0.4 - 0.95) * math.cos(tilt) - 0.93 * math.sin(tilt)) * METER)
    y, x = (np.mgrid[0:64, 0:64] - 31.5) / 32 * radius * METER
    spots = [middle[1] + y * math.cos(tilt), middle[0] + x]
    model, painted = (np.stack([ndimage.map_coordinates(source[..., i], spots, order=1) for i in range(3)], axis=2) for source in (np.asarray(load(folder, "full", 0)).astype(float), paint))
    round_ = np.hypot(*(np.mgrid[0:64, 0:64] - 31.5))
    face = round_ < 27
    colors = model * np.percentile(painted[face], 95, axis=0) / np.percentile(model[face], 80, axis=0)
    Image.fromarray(np.dstack([np.clip(colors, 0, 255), np.clip(32 - round_, 0, 1) * 255]).astype("uint8"), "RGBA").save(ROOT / "assets/map/van_hub.png")


if __name__ == "__main__":
    if sys.argv[1] == "guide":
        guide(Path(sys.argv[2]), sys.argv[3:])
    else:
        cut(Path(sys.argv[2]), Path(sys.argv[3]))
