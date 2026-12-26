"""Splits the title painting into the layers that the animated title screen moves.

Run from the repository root:
    python tools/title_art/build_layers.py [--sheet <picture to write for checking>]

It reads storm_final.jpg and fighters.png (from find_fighters.py) and writes to assets/title/:
- storm_back.jpg: the battlefield without fighters, lightning and painted rain.
- storm_drift.png: where the clouds may move (white) without touching the horizon or a fighter's outline.
- <fighter>.webp: one fighter each. A fighter brings along a soft rim of the sky behind it, so fur and whiskers keep
  their painted edge while the fighter moves a little.
- bolt_main.jpg, bolt_right.jpg, magic.jpg: light on black, for additive drawing.
The boxes below are positions on the 2688x1792 painting, and scenes/UI/TitlePainting.tscn uses the same ones. Where each
fighter's layer lies is written into that scene. How the parts of a fighter move stays as it is there, so that needs a
look when a fighter changes shape.
"""

from __future__ import annotations

import argparse
import re
from pathlib import Path

import numpy as np
import scipy.ndimage as ndi
from PIL import Image

HERE: Path = Path(__file__).resolve().parent
OUT: Path = HERE.parents[1] / "assets" / "title"
SCENE: Path = HERE.parents[1] / "scenes" / "UI" / "TitlePainting.tscn"
SIZE: tuple[int, int] = (2688, 1792)
FIGHTERS: list[str] = ["ninja", "frisky", "wizard", "jester", "white", "king"]
# The node of a fighter in the scene, whose material has the same name in small letters.
NODES: dict[str, str] = {"ninja": "Ninja", "frisky": "Frisky", "wizard": "Wizard", "jester": "Jester", "white": "WhiteMouse", "king": "King"}
# Left, top, right, bottom of each light, found inside its box only.
LIGHTS: dict[str, tuple[int, int, int, int]] = {
    "bolt_main": (1180, 190, 1760, 1090),
    "bolt_right": (1850, 210, 2240, 620),
    "magic": (440, 420, 700, 800),
}
RIM: float = 30.0  # how far a fighter's rim of sky reaches, in pixels
PAD: int = 80  # room around a fighter for its movement
HORIZON: int = 640  # the sky above moves, the ground below is drawn by itself
HIDDEN: int = 70  # how far a fighter is painted on behind another one


def fill(image: np.ndarray, known: np.ndarray) -> np.ndarray:
    """Fills the unknown area smoothly from the known pixels around it, from coarse to fine."""
    if min(image.shape[:2]) <= 4 or known.all():
        total = max(float(known.sum()), 1e-6)
        return np.where(known[..., None] > 0, image, (image * known[..., None]).sum((0, 1)) / total)
    h, w = image.shape[:2]
    weight = known.astype(np.float32)
    pad = ((0, h % 2), (0, w % 2))
    wp, ip = np.pad(weight, pad), np.pad(image * weight[..., None], pad + ((0, 0),))
    half = lambda a: a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]
    small_w, small = half(wp), half(ip)
    small = small / np.maximum(small_w, 1e-6)[..., None]
    small = fill(small.astype(np.float32), np.minimum(small_w, 1.0) * (small_w > 0))
    big = np.stack([ndi.zoom(small[..., c], 2, order=1, mode="nearest", grid_mode=True)[:h, :w] for c in range(3)], -1)
    return image * weight[..., None] + big * (1 - weight[..., None])


def smooth(low: float, high: float, value: np.ndarray) -> np.ndarray:
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def save(image: np.ndarray, name: str, **options: int) -> None:
    path: Path = OUT / name
    Image.fromarray(np.round(image.clip(0, 1) * 255).astype(np.uint8)).save(path, **options)
    print(f"{name}: {image.shape[1]}x{image.shape[0]}, {path.stat().st_size // 1024} KB")


def fit_scene(boxes: dict[str, tuple[int, int, int, int]]) -> None:
    """Writes left, top, width and height of the fighters' layers into the scene."""
    scene = SCENE.read_bytes().decode("utf-8")
    for name, (left, top, width, height) in boxes.items():
        node: str = NODES[name]
        corner, size = f"Vector2({left}.0, {top}.0)", f"Vector2({width}.0, {height}.0)"
        for start, value, new in (
            (f'type="ShaderMaterial" id="{node.lower()}"]', "shader_parameter/origin", corner),
            (f'type="ShaderMaterial" id="{node.lower()}"]', "shader_parameter/picture_size", size),
            (f'[node name="{node}" type="Sprite2D"', "position", corner),
        ):
            at = scene.index(start)
            scene = scene[:at] + re.sub(rf"(\n{value} = )Vector2\([^)]*\)", lambda found: found[1] + new, scene[at:], count=1)
    SCENE.write_bytes(scene.encode("utf-8"))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--sheet", type=Path, help="also write a picture for checking the layers")
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)

    painting = np.asarray(Image.open(HERE / "storm_final.jpg").convert("RGB").resize(SIZE, Image.LANCZOS), np.float32) / 255
    masks = np.asarray(Image.open(HERE / "fighters.png").convert("RGB"))
    who, solid = masks[..., 0] // 40, masks[..., 1].astype(np.float32) / 255
    ys, xs = np.mgrid[0 : SIZE[1], 0 : SIZE[0]].astype(np.float32)
    outside = ndi.distance_transform_edt(solid < 0.03)  # distance to the closest fighter

    # The light of a bolt or flame is what stands out from the sky around it.
    sky = painting.copy()
    lights: dict[str, np.ndarray] = {}
    for name, (l, t, r, b) in LIGHTS.items():
        area = (slice(t, b), slice(l, r))
        crop, free = sky[area], solid[area] < 0.03
        # Violet light is strong in blue; the fire behind the flame is not.
        glow = crop[..., 2] if name == "magic" else crop.max(-1)
        around = ndi.percentile_filter(glow[::3, ::3], 25, size=31)
        around = ndi.zoom(ndi.gaussian_filter(around, 6), 3, order=1)[: glow.shape[0], : glow.shape[1]]
        around = np.pad(around, ((0, glow.shape[0] - around.shape[0]), (0, glow.shape[1] - around.shape[1])), mode="edge")
        bright = ndi.gaussian_filter(glow, 1.0) - around > (0.07 if name == "magic" else 0.085)
        if name != "magic":  # thin twigs are faint, but sharper than any cloud
            bright |= ndi.gaussian_filter(glow, 0.8) - ndi.gaussian_filter(glow, 7) > 0.03
        bright &= crop[..., 2] > crop[..., 0] * 0.85  # the campfire and its sparks are no lightning
        pieces, count = ndi.label(bright & free)
        sizes = ndi.sum(np.ones_like(pieces), pieces, range(1, count + 1))
        bright = np.isin(pieces, 1 + np.nonzero(sizes > 160)[0])
        bright = ndi.binary_dilation(bright, iterations=7)
        edge = np.minimum.reduce([xs[area] - l, r - 1 - xs[area], ys[area] - t, b - 1 - ys[area]])
        bright &= edge > 4
        clean = fill(crop, (~bright & free).astype(np.float32))
        soft = ndi.gaussian_filter((bright & free).astype(np.float32), 2.5)[..., None]
        clean = crop * (1 - soft) + clean * soft
        lights[name] = np.clip(crop - clean, 0, 1) * smooth(0, 24, edge)[..., None] * free[..., None]
        sky[area] = np.where(free[..., None], clean, crop)
        print(f"{name}: light on {bright.mean():.1%} of its box")

    # Painted rain in the open sky on the right goes, since real rain falls there.
    calm = sky.copy()
    for c in range(3):
        calm[..., c] = ndi.gaussian_filter(ndi.grey_opening(sky[..., c], size=(1, 9)), 1.0)
    dry = smooth(1500, 1800, xs) * (1 - smooth(560, 760, ys)) * smooth(4, 16, outside)
    sky = sky * (1 - dry[..., None]) + calm * dry[..., None]

    back = fill(sky, (ndi.binary_dilation(solid > 0.03, iterations=5) == 0).astype(np.float32))
    save(back, "storm_back.jpg", quality=93)
    drift = (1 - smooth(400, HORIZON, ys)) * smooth(RIM + 5, 190, outside)
    save(np.asarray(Image.fromarray((drift * 255).astype(np.uint8)).resize((336, 224), Image.BOX), np.float32) / 255, "storm_drift.png")
    for name, light in lights.items():
        save(light, f"{name}.jpg", quality=92)

    # Earlier fighters stand in front, so the later ones are painted on a little behind them.
    layers: dict[str, tuple[np.ndarray, int, int]] = {}
    for k, name in enumerate(FIGHTERS):
        own = who == k + 1
        core = own & (solid > 0.9)
        in_front = np.isin(who, range(1, k + 1)) & (solid > 0.03)
        behind = in_front & (ndi.distance_transform_edt(~core) < HIDDEN)
        rim = (solid < 0.9) & ~in_front
        reach = ndi.distance_transform_edt(~(own & (solid > 0.5)))
        alpha = ndi.gaussian_filter((own | behind).astype(np.float32), 0.8) * np.where(solid > 0.03, 1, 0)
        alpha = np.maximum(alpha, np.where(rim, 1 - smooth(5, RIM, reach), 0))
        alpha = np.where((solid > 0.03) & ~own & ~behind & (reach > 1.5), 0, alpha)
        colors = fill(sky, (own | (solid < 0.03)).astype(np.float32)) if not in_front.any() else None
        yy, xx = np.nonzero(alpha > 0.004)
        l, t = max(int(xx.min()) - PAD, 0), max(int(yy.min()) - PAD, 0)
        r, b = min(int(xx.max()) + PAD, SIZE[0]), min(int(yy.max()) + PAD, SIZE[1])
        area = (slice(t, b), slice(l, r))
        if colors is None:
            hidden = fill(sky[area], core[area].astype(np.float32))  # the fighter's own colors, carried on
            colors = np.where((in_front | ((who != k + 1) & (solid > 0.03)))[area][..., None], hidden, sky[area])
        else:
            colors = np.where(((who != k + 1) & (solid > 0.03))[area][..., None], fill(sky[area], core[area].astype(np.float32)), sky[area])
        layer = np.dstack([colors, alpha[area]])
        layers[name] = (layer, l, t)
        save(layer, f"{name}.webp", quality=92, method=6, exact=True)
        print(f"  position ({l}, {t}), feet at y {int(np.nonzero(own & (solid > 0.5))[0].max())}")

    fit_scene({name: (l, t, layer.shape[1], layer.shape[0]) for name, (layer, l, t) in layers.items()})

    # Put together again, the layers give back the painting (apart from the removed rain).
    again = back.copy()
    for name in reversed(FIGHTERS):
        layer, l, t = layers[name]
        area = (slice(t, t + layer.shape[0]), slice(l, l + layer.shape[1]))
        again[area] = again[area] * (1 - layer[..., 3:]) + layer[..., :3] * layer[..., 3:]
    for name, light in lights.items():
        l, t, r, b = LIGHTS[name]
        again[t:b, l:r] = np.minimum(again[t:b, l:r] + light, 1)
    off = np.abs(again - painting).mean(-1)
    print(f"difference to the painting: mean {off.mean() * 255:.2f}, near fighters {off[(outside < 40)].mean() * 255:.2f}, "
          f"worst 0.1% {np.quantile(off, 0.999) * 255:.0f} of 255")
    if args.sheet:
        half = lambda a: Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8)).resize((900, 600), Image.LANCZOS)
        sheet = Image.new("RGB", (1800, 1200))
        sheet.paste(half(back), (0, 0))
        glow = np.zeros_like(back)
        for name, light in lights.items():
            l, t, r, b = LIGHTS[name]
            glow[t:b, l:r] = light
        sheet.paste(half(glow), (900, 0))
        apart = np.full_like(back, 0.45)
        for name in reversed(FIGHTERS):
            layer, l, t = layers[name]
            area = (slice(t, t + layer.shape[0]), slice(l, l + layer.shape[1]))
            apart[area] = apart[area] * (1 - layer[..., 3:]) + layer[..., :3] * layer[..., 3:]
        sheet.paste(half(apart), (0, 600))
        sheet.paste(half(off[..., None].repeat(3, -1) * 6), (900, 600))
        sheet.save(args.sheet, quality=85)


if __name__ == "__main__":
    main()
