"""Cuts the lake and the river out of the level map's painting and works out how the water runs, for the water shader.

    python tools/map_art/water.py            # the water_*.png and noise.png in assets/map/, and where they go in LevelMap.tscn
    python tools/map_art/water.py --check    # also captures/new/water_check.png: the cut and the current on the painting

The shader moves the painted ripples themselves, so the water keeps the look of the painting. For that it needs:

- water_shade.png: the water without its ripples, and what is water at all (alpha). Shadows such as the ones under the
  bridges are in here, so they stay where they are.
- water_ripples.png: only the ripples, around a middle gray. They go on behind bridges and the dock, mirrored, since
  ripples that come out from under a bridge need to come from somewhere.
- water_flow.png: direction and speed of the current (red and green, 0.5 is still), and a patchy delay (blue).
- noise.png: clouds for the smoke (red) and a pattern for the glints on the water (green).

The current is that of a real one: water wells up all over the lake and leaves at the end of the river, along the
banks. All outlines are in pixels of assets/map/map_ground.jpg, from the corner LEFT, TOP. Another painting needs them
again.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage, sparse
from scipy.sparse.linalg import spsolve

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets/map"
GROUND = 1.6  # pixels of the painting for a pixel of the map
LEFT, TOP, RIGHT, BOTTOM = 728, 480, 1352, 2064
COARSE = 4  # the current is worked out for squares of this many pixels
SMOOTH = 9.0  # ripples are what is finer than this
LAKE_END = 250  # the lake is above this, the river below

# Where water can be. The colors decide the rest.
LAKE = [(20, 20), (545, 20), (545, 215), (590, 260), (588, 372), (505, 372), (505, 245), (215, 262), (20, 262)]
HUT = [(247, 300), (260, 210), (358, 157), (455, 208), (450, 300)]
RIVER = [
    [(455, 436), (590, 436), (622, 540), (622, 640), (604, 690), (604, 780), (560, 930), (452, 930), (454, 790), (500, 690), (515, 560)],
    [(400, 1020), (560, 1020), (560, 1290), (430, 1450), (400, 1584), (230, 1584), (230, 1470), (270, 1410), (400, 1310), (380, 1130)],
]
# Where water goes on out of sight: under the two bridges, and behind the dock and the lighthouse.
HIDDEN = [
    [(516, 350), (586, 350), (560, 460), (484, 460)],
    [(456, 905), (550, 905), (532, 1045), (436, 1045)],
    [(368, 50), (460, 50), (456, 215), (366, 215)],
    [(100, 50), (195, 50), (205, 250), (112, 250)],
]


# What stands in the water. Ripples right beside it have some of it in them and would carry that away.
OBJECTS = [HUT, *HIDDEN]
FROM_NEARBY = [(30, 0), (-30, 0), (0, -50), (0, 50), (60, 0), (-60, 0), (0, -100), (0, 100), (60, -100), (110, 0), (-110, 0)]


def draw(*outlines: list[tuple[int, int]]) -> np.ndarray:
    mask = Image.new("L", (RIGHT - LEFT, BOTTOM - TOP))
    for outline in outlines:
        ImageDraw.Draw(mask).polygon(outline, fill=1)
    return np.asarray(mask) > 0


def find_water(picture: np.ndarray) -> np.ndarray:
    red, green, blue = picture[..., 0], picture[..., 1], picture[..., 2]
    # The lake lies between gray rocks and snow, so it needs to be plainly blue. The banks of the river are green and
    # brown, so even its gray shallows can be told from them.
    lake = draw(LAKE) & ~draw(HUT) & (blue > red + 22) & (blue > green - 12) & (red < 165)
    river = draw(*RIVER) & (blue > red - 3) & (blue > green - 30)
    water = ndimage.binary_closing(lake | river, iterations=3)
    water = ndimage.binary_opening(ndimage.binary_fill_holes(water), iterations=2)
    parts, count = ndimage.label(water)
    sizes = ndimage.sum(water, parts, range(1, count + 1))
    return np.isin(parts, 1 + np.flatnonzero(sizes > 1500))


def find_current(bed: np.ndarray) -> np.ndarray:
    """Direction and speed of the current for every pixel, about 1 in the middle of the river."""
    height, width = bed.shape[0] // COARSE, bed.shape[1] // COARSE
    wet = bed.reshape(height, COARSE, width, COARSE).mean(axis=(1, 3)) > 0.5
    parts, _ = ndimage.label(wet)
    wet = parts == 1 + np.argmax(ndimage.sum(wet, parts, range(1, parts.max() + 1)))
    index = np.full(wet.shape, -1)
    index[wet] = np.arange(wet.sum())
    rows, columns = np.nonzero(wet)
    gives = np.where(rows < LAKE_END // COARSE, 1.0, 0.0)
    matrix = sparse.lil_matrix((len(rows), len(rows)))
    for i, (y, x) in enumerate(zip(rows, columns)):
        for v, u in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if v == height:
                matrix[i, i] += 1.0  # the river leaves the picture here
            elif 0 <= v and 0 <= u < width and wet[v, u]:
                matrix[i, i] += 1.0
                matrix[i, index[v, u]] -= 1.0
    pressure = np.zeros(wet.shape)
    pressure[wet] = spsolve(matrix.tocsr(), gives)
    nearest = ndimage.distance_transform_edt(~wet, return_distances=False, return_indices=True)
    filled = pressure[nearest[0], nearest[1]]
    down, right = np.gradient(ndimage.gaussian_filter(filled, 1.0))
    flow = -np.dstack([right, down])
    speed = np.linalg.norm(flow, axis=2, keepdims=True)
    direction = flow / np.maximum(speed, 1e-9)
    river = wet & (np.arange(height)[:, None] > LAKE_END // COARSE)
    # The lake would hardly move next to the river, and narrow places would race.
    speed = np.minimum((speed / np.median(speed[river])) ** 0.6, 1.3)
    # Water stands still at the bank.
    shore = ndimage.distance_transform_edt(np.pad(wet, ((0, 9), (0, 0)), mode="edge"))[:height]
    flow = direction * speed * np.clip((shore - 0.8) / 4.5, 0.0, 1.0)[..., None]
    flow[~wet] = 0.0
    return flow


def make_noise(size: int, steepness: float, seed: int, coarsest: float = 2.0, finest: float = 1000.0) -> np.ndarray:
    """Clouds from 0 to 1 that can be tiled."""
    waves = np.hypot(np.fft.fftfreq(size)[:, None], np.fft.fftfreq(size)[None]) * size
    strength = np.where((waves >= coarsest) & (waves <= finest), np.maximum(waves, 1.0) ** -steepness, 0.0)
    clouds = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).normal(size=(size, size))) * strength).real
    return np.clip(0.5 + clouds / clouds.std() * 0.19, 0.0, 1.0)


def save(name: str, picture: np.ndarray) -> None:
    Image.fromarray(np.clip(picture * 255.0, 0, 255).round().astype("uint8")).save(ASSETS / name, optimize=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    picture = np.asarray(Image.open(ASSETS / "map_ground.jpg").convert("RGB").crop((LEFT, TOP, RIGHT, BOTTOM))).astype(float) / 255.0
    height, width = picture.shape[:2]
    water = find_water(picture * 255.0)

    # A pixel at the rim still has some of the bank in it.
    inside = ndimage.distance_transform_edt(np.pad(water, ((0, 9), (0, 0)), mode="edge"))[:height]
    sure = (inside > 2.0) & (ndimage.distance_transform_edt(~draw(*OBJECTS)) > 7.0)
    weight = ndimage.gaussian_filter(sure.astype(float), SMOOTH)
    nearest = ndimage.distance_transform_edt(weight < 0.02, return_distances=False, return_indices=True)
    shade = np.dstack([ndimage.gaussian_filter(picture[..., i] * sure, SMOOTH) / np.maximum(weight, 1e-6) for i in range(3)])
    shade = shade[nearest[0], nearest[1]]
    ripples = np.where(sure[..., None], picture - shade, 0.0)
    # Behind what covers the water, the ripples are mirrored at its rim. Where that would bring the foam of a bank, they
    # come from open water nearby.
    open_water = sure & (inside > 10.0)
    place = np.indices(sure.shape)
    source = np.stack(ndimage.distance_transform_edt(~sure, return_distances=False, return_indices=True))
    missing = ~sure
    moves = [2 * (source - place)] + [np.array([y, x])[:, None, None] for y, x in FROM_NEARBY]
    for move in moves:
        there = place + move
        fits = (there >= 0).all(axis=0) & (there[0] < height) & (there[1] < width)
        there = np.where(fits, there, 0)
        found = missing & fits & open_water[there[0], there[1]]
        source[:, found] = there[:, found]
        missing &= ~found
    far = ndimage.distance_transform_edt(~sure) > 70
    ripples = np.where(far[..., None], 0.0, ripples[source[0], source[1]])

    flow = find_current(water | draw(*HIDDEN))
    delay = np.tile(make_noise(128, 1.6, 3, 1.0, 4.0), (4, 2))[:flow.shape[0], :flow.shape[1]]
    alpha = np.clip((inside - 1.0) / 2.5, 0.0, 1.0)
    small = np.dstack([shade, alpha]).reshape(height // 2, 2, width // 2, 2, 4).mean(axis=(1, 3))
    save("water_shade.png", small)
    save("water_ripples.png", ripples / 2.0 + 0.5)
    save("water_flow.png", np.dstack([flow / 3.0 + 0.5, delay]))
    save("noise.png", np.dstack([make_noise(256, 2.3, 1), make_noise(256, 0.6, 2, 10.0, 34.0), np.zeros((256, 256))]))
    speed = np.linalg.norm(flow, axis=2)
    print(f"water: {water.mean():.1%} of the cut, fastest {speed.max():.2f}, ripples lost to the 8 bits: {np.mean(np.abs(ripples) > 1.0):.2%}")
    print(f"offset = Vector2({LEFT / GROUND:g}, {TOP / GROUND:g}), size = Vector2({width / GROUND:g}, {height / GROUND:g})")

    if args.check:
        look = picture * 0.55
        look[water] = look[water] * 0.5 + np.array([0.5, 0.0, 0.5])
        sheet = Image.fromarray((look * 255).astype("uint8"))
        pen = ImageDraw.Draw(sheet)
        for y in range(3, flow.shape[0], 6):
            for x in range(3, flow.shape[1], 6):
                if speed[y, x] > 0.03:
                    start = np.array([x, y]) * COARSE
                    pen.line([tuple(start), tuple(start + flow[y, x] * 20)], fill="white")
                    pen.ellipse([tuple(start - 1), tuple(start + 1)], fill="yellow")
        both = Image.new("RGB", (2 * width + 10, height // 2))
        both.paste(sheet.crop((0, 0, width, height // 2)), (0, 0))
        both.paste(sheet.crop((0, height // 2, width, height)), (width + 10, 0))
        both.save(ROOT / "captures/new/water_check.png")


if __name__ == "__main__":
    main()
