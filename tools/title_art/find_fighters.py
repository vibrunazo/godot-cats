"""Finds the six fighters in the title painting and writes one mask for each.

Run from the repository root with the Python of the Smooth Generator's cutout tool, which has the models:
    D:/docs/assets/generator/engines/rembg/.venv/Scripts/python.exe tools/title_art/find_fighters.py <work folder>

BiRefNet outlines each team with soft edges, SAM tells the overlapping fighters apart from the points below.
The result is fighters.png (red: which fighter, green: how solid the pixel is), which build_layers.py uses, so this
only needs to run again for another painting.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

import numpy as np
import onnxruntime as ort
import scipy.ndimage as ndi
from PIL import Image

HERE: Path = Path(__file__).resolve().parent
GENERATOR: str = "D:/docs/assets/generator/gen.py"
SIZE: tuple[int, int] = (2688, 1792)
TEAMS: dict[str, tuple[int, int, int, int]] = {"cats": (260, 420, 1400, 1460), "mice": (1340, 420, 2500, 1460)}

# Points on each part, on a 1344x896 copy of the painting. Earlier fighters are in front of later ones. A fighter can
# have several parts, since SAM leaves out things like the throwing star when asked for the whole ninja.
FIGHTERS: dict[str, tuple[str, list[list[tuple[int, int]]]]] = {
    "ninja": ("cats", [
        [(300, 480), (290, 590), (205, 683), (385, 690), (172, 560), (230, 450), (330, 520)],
        [(235, 545), (200, 505), (290, 535), (268, 615), (185, 590)],
    ]),
    "frisky": ("cats", [
        [(520, 470), (565, 390), (395, 540), (425, 635), (590, 640), (500, 545), (628, 512), (568, 552)],
        [(495, 405), (480, 430)],
    ]),
    "wizard": ("cats", [
        [(380, 440), (395, 345), (395, 300), (490, 365), (305, 395)],
        [(355, 560), (425, 505), (400, 510)],
        [(470, 622)],
    ]),
    "jester": ("mice", [
        [(1040, 490), (1080, 445), (1110, 520), (1060, 590), (1010, 690), (1150, 690), (1170, 590), (1120, 600), (1084, 625), (1045, 628), (1118, 628)],
        [(1010, 455), (985, 468)],
        [(1003, 614), (996, 618)],
        [(1066, 429), (1085, 436), (1094, 446)],
        [(1077, 470), (1072, 478)],
        [(1005, 502), (1012, 514), (1022, 500)],
        [(1104, 454)],
        [(1003, 568), (1008, 586)],
    ]),
    "white": ("mice", [
        [(760, 460), (790, 520), (740, 630), (860, 630), (710, 510), (797, 430), (840, 565), (800, 560)],
        [(872, 586)],
    ]),
    "king": ("mice", [
        [(930, 340), (915, 285), (960, 430), (1030, 370), (1160, 400), (910, 570), (900, 650), (870, 400), (950, 480)],
        [(1150, 390), (1195, 420), (1190, 475)],
        [(975, 560), (985, 545)],
        [(862, 542), (884, 522)],
        [(1075, 652)],
    ]),
}

# The tip of the ninja's black tail, which neither model sees against the smoke: the box holding it and the brightness
# (0 to 255) that parts it from the sky behind.
TAIL: tuple[int, int, int, int] = (300, 1040, 362, 1168)
TAIL_BRIGHTNESS: int = 64


class Sam:
    """SAM with point prompts. Keeps the mask with the best score and refines it twice."""

    def __init__(self) -> None:
        ort.preload_dlls()  # the CUDA libraries that came with the tool's Python packages
        folder: Path = Path.home() / ".rembg/models/sam"
        providers: list[str] = ["CUDAExecutionProvider", "CPUExecutionProvider"]
        self.encoder = ort.InferenceSession(str(folder / "sam_vit_b_01ec64.encoder.onnx"), providers=providers)
        self.decoder = ort.InferenceSession(str(folder / "sam_vit_b_01ec64.decoder.onnx"), providers=providers)

    def look_at(self, image: Image.Image) -> None:
        self.image = image
        self.scale: float = min(1024 / image.width, 684 / image.height)
        small = image.resize((round(image.width * self.scale), round(image.height * self.scale)), Image.LANCZOS)
        self.small: tuple[int, int] = small.size
        canvas = np.zeros((684, 1024, 3), np.float32)
        canvas[: small.height, : small.width] = np.asarray(small)
        self.seen = self.encoder.run(None, {self.encoder.get_inputs()[0].name: canvas})[0]

    def mask(self, wanted: list[tuple[float, float]], unwanted: list[tuple[float, float]]) -> np.ndarray:
        points = np.array(wanted + unwanted, np.float32) * self.scale
        coords = np.concatenate([points, [[0, 0]]])[None].astype(np.float32)
        labels = np.array([1] * len(wanted) + [0] * len(unwanted) + [-1], np.float32)[None]
        rough, known = np.zeros((1, 1, 256, 256), np.float32), np.zeros(1, np.float32)
        for _ in range(3):
            masks, scores, roughs = self.decoder.run(None, {
                "image_embeddings": self.seen, "point_coords": coords, "point_labels": labels,
                "mask_input": rough, "has_mask_input": known, "orig_im_size": np.array([684, 1024], np.float32)})
            best: int = int(scores[0].argmax())
            rough, known = roughs[:, best : best + 1], np.ones(1, np.float32)
        found = masks[0, best][: self.small[1], : self.small[0]].astype(np.float32)
        return np.asarray(Image.fromarray(found).resize(self.image.size, Image.BICUBIC)) > 0


def main() -> None:
    work: Path = Path(sys.argv[1])
    painting = Image.open(HERE / "storm_final.jpg").convert("RGB").resize(SIZE, Image.LANCZOS)
    sam = Sam()
    who = np.zeros((SIZE[1], SIZE[0]), np.uint8)
    solid = np.zeros((SIZE[1], SIZE[0]), np.uint8)
    for team, box in TEAMS.items():
        crop = painting.crop(box)
        path: Path = work / f"{team}.png"
        outline: Path = work / f"{team}_cutout_mask.png"
        if not outline.exists():
            crop.save(path)
            subprocess.run([sys.executable, GENERATOR, "image", "cutout", "--image", str(path), "--mask",
                            "--name", f"{team}_cutout", "--out", str(work)], check=True, timeout=100)
        alpha = np.array(Image.open(outline))
        sam.look_at(crop)
        names: list[str] = [name for name, (side, _) in FIGHTERS.items() if side == team]
        place = lambda p: (p[0] * 2 - box[0], p[1] * 2 - box[1])
        label = np.zeros(alpha.shape, np.uint8)
        for name in names:
            others = [place(p) for other in names if other != name for part in FIGHTERS[other][1] for p in part]
            for k, part in enumerate(FIGHTERS[name][1]):
                near = others if k == 0 else [
                    p for p in others if min(np.hypot(p[0] - q[0] * 2 + box[0], p[1] - q[1] * 2 + box[1]) for q in part) < 260]
                found = sam.mask([place(p) for p in part], near)
                # Pieces without a point in them are look-alikes, such as another mouse's ear.
                pieces, _ = ndi.label(ndi.binary_opening(found, iterations=2))
                hit = {int(pieces[int(p[1]), int(p[0])]) for p in map(place, part)} - {0}
                # A few pixels more, or the edge of whoever is in front stays on the one behind.
                found = ndi.binary_dilation(np.isin(pieces, list(hit)), iterations=4) & (label == 0)
                print(f"{name} part {k}: {found.mean():.1%} of the crop")
                label[found] = list(FIGHTERS).index(name) + 1
        if team == "cats":
            left, top, right, bottom = (TAIL[0] - box[0], TAIL[1] - box[1], TAIL[2] - box[0], TAIL[3] - box[1])
            area = (slice(top, bottom), slice(left, right))
            gray = np.asarray(crop.convert("L"), float)[area]
            tail = ndi.gaussian_filter(ndi.binary_opening(gray < TAIL_BRIGHTNESS, iterations=2).astype(float), 1.5)
            alpha[area] = np.maximum(alpha[area], (tail * 255).astype(np.uint8))
            label[area][(tail > 0.02) & (label[area] == 0)] = 1
        # Everything in the outline that no part covers goes to the closest fighter.
        nearest = ndi.distance_transform_edt(label == 0, return_distances=False, return_indices=True)
        label = label[nearest[0], nearest[1]]
        area = (slice(box[1], box[3]), slice(box[0], box[2]))
        who[area] = np.where(alpha > 4, label, who[area])
        solid[area] = np.maximum(solid[area], np.where(alpha > 4, alpha, 0))
    Image.fromarray(np.dstack([who * 40, solid, np.zeros_like(who)])).save(HERE / "fighters.png", optimize=True)

    colors = np.array([(0, 0, 0), (60, 60, 230), (255, 170, 40), (180, 80, 255), (40, 220, 90), (240, 240, 240), (220, 40, 40)], float)
    view = np.asarray(painting).astype(float) * 0.5 + colors[who] * (solid[..., None] / 255) * 0.45
    Image.fromarray(view.clip(0, 255).astype(np.uint8)).crop((260, 420, 2500, 1460)).resize((1344, 624)).save(work / "fighters.jpg", quality=85)


if __name__ == "__main__":
    main()
