"""Cuts the diner's sign out of the level map's painting, for a layer above the van, which passes behind it.

    python tools/map_art/cut_front.py        # assets/map/diner_sign.png, and where it goes in LevelMap.tscn

The outlines are in pixels of assets/map/map_ground.jpg, from its place LEFT, TOP. Finding the board by its red gave a
ragged rim, since the JPEG blurs colors. The cut stays a little inside the sign and has soft edges, so nothing of the
land behind comes along. The ground below still shows the sign too, so a pixel less at the rim cannot be seen.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
GROUND = 1.6  # pixels of the painting for a pixel of the map
FINER = 8
LEFT, TOP, RIGHT, BOTTOM = 2560, 1076, 2708, 1318
BOARD = [(12.5, 11.2), (135.5, 11.2), (136, 22), (127.5, 70.6), (7.5, 70.6), (8.2, 58), (12, 18)]
ROUND = 6  # radius of the corners of the board
POST = [(70.3, 69), (80.3, 69), (74, 110), (67.8, 150), (62.5, 175), (59, 200), (54, 225), (52.5, 236), (48.7, 239.2), (42.5, 238.7), (39.5, 235), (40, 231), (45.3, 225), (49.8, 200), (52.3, 175), (57, 150), (65.3, 110)]


def draw(outline: list[tuple[float, float]]) -> np.ndarray:
    mask = Image.new("L", ((RIGHT - LEFT) * FINER, (BOTTOM - TOP) * FINER))
    ImageDraw.Draw(mask).polygon([(x * FINER, y * FINER) for x, y in outline], fill=1)
    return np.asarray(mask) > 0


def main() -> None:
    width, height = RIGHT - LEFT, BOTTOM - TOP
    picture = np.asarray(Image.open(ROOT / "assets/map/map_ground.jpg").convert("RGB").crop((LEFT, TOP, RIGHT, BOTTOM))).astype(float)
    # Round corners: everything a disc inside the board can reach.
    inner = ndimage.distance_transform_edt(draw(BOARD)) >= ROUND * FINER
    board = ndimage.distance_transform_edt(~inner) <= ROUND * FINER
    shape = ndimage.distance_transform_edt(board | draw(POST)) > FINER * 0.8
    alpha = ndimage.gaussian_filter(shape.astype(float), FINER * 0.4).reshape(height, FINER, width, FINER).mean(axis=(1, 3))
    # The rim takes its color from just inside.
    nearest = ndimage.distance_transform_edt(alpha < 0.98, return_distances=False, return_indices=True)
    picture = picture[nearest[0], nearest[1]]
    Image.fromarray(np.dstack([picture, alpha * 255]).round().astype("uint8"), "RGBA").save(ROOT / "assets/map/diner_sign.png")
    foot = max(y for _, y in POST) + TOP
    print(f"position = Vector2({LEFT / GROUND:g}, {TOP / GROUND:g}), scale = {1 / GROUND:g}, foot at y {foot / GROUND:g}")


if __name__ == "__main__":
    main()
