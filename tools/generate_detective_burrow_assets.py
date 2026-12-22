"""Generate style-matched PNG assets for Detective Cat (Cat04) and Burrowing Rodent.

Run from the repository root:
    python tools/generate_detective_burrow_assets.py
"""

from __future__ import annotations

import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ASSETS_DIR: str = "assets"
SS: int = 4  # 4x supersampling factor for crisp anti-aliased vector shapes


def _rgba(r: int, g: int, b: int, a: int = 255) -> tuple[int, int, int, int]:
    return (r, g, b, a)


def _add_drop_shadow(img: Image.Image, radius: float = 4.0, alpha_scale: float = 0.45, offset: tuple[int, int] = (0, 2)) -> Image.Image:
    """Apply a soft dark drop shadow behind an RGBA image (matching game sprite shading)."""
    alpha: Image.Image = img.split()[3]
    shadow_alpha: Image.Image = alpha.point(lambda p: int(p * alpha_scale))
    shadow_alpha = shadow_alpha.filter(ImageFilter.GaussianBlur(radius=radius))
    shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    black = Image.new("RGBA", img.size, (18, 12, 8, 255))
    shadow.paste(black, offset, shadow_alpha)
    return Image.alpha_composite(shadow, img)


def _recolor_fur_from_cat01(img: Image.Image) -> Image.Image:
    """Recolor warm golden Cat01 fur pixels into cool slate-blue British Shorthair fur.

    Preserves dark whiskers/mouth/eyes, pink nose, and original drop-shadow alpha.
    """
    arr: np.ndarray = np.array(img.convert("RGBA"), dtype=np.float32)
    r: np.ndarray = arr[:, :, 0]
    g: np.ndarray = arr[:, :, 1]
    b: np.ndarray = arr[:, :, 2]
    a: np.ndarray = arr[:, :, 3]

    # Identify golden-orange fur pixels: warm (R > B + 20, G > B + 10) and non-black
    maxc: np.ndarray = np.maximum(np.maximum(r, g), b)
    minc: np.ndarray = np.minimum(np.minimum(r, g), b)
    sat: np.ndarray = np.zeros_like(maxc)
    np.divide(maxc - minc, maxc, out=sat, where=maxc > 1.0)
    is_warm_fur: np.ndarray = (r > b + 15.0) & (g > b + 5.0) & (sat > 0.22) & (a > 5.0)

    # Luminance-mapped cool slate-blue-gray palette:
    # Dark shaded edge ~(52, 62, 78), mid fur ~(118, 134, 158), lit center ~(166, 182, 204)
    lum: np.ndarray = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
    t: np.ndarray = np.clip((lum - 0.18) / 0.62, 0.0, 1.0)
    new_r: np.ndarray = 50.0 + t * 122.0
    new_g: np.ndarray = 60.0 + t * 126.0
    new_b: np.ndarray = 78.0 + t * 130.0

    # Blend smoothly with saturation factor so edge antialiasing stays seamless
    blend: np.ndarray = np.where(is_warm_fur, np.clip((sat - 0.18) / 0.25, 0.0, 1.0), 0.0)
    arr[:, :, 0] = r * (1.0 - blend) + new_r * blend
    arr[:, :, 1] = g * (1.0 - blend) + new_g * blend
    arr[:, :, 2] = b * (1.0 - blend) + new_b * blend
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def _draw_radial_shaded_ellipse(
    size: tuple[int, int],
    bbox: tuple[float, float, float, float],
    center_color: tuple[int, int, int],
    edge_color: tuple[int, int, int],
    light_offset: tuple[float, float] = (-0.18, -0.22),
) -> Image.Image:
    """Create a smooth radially-shaded ellipse (no harsh flat fills)."""
    w, h = size
    x0, y0, x1, y1 = bbox
    cx: float = (x0 + x1) * 0.5
    cy: float = (y0 + y1) * 0.5
    rx: float = max((x1 - x0) * 0.5, 1.0)
    ry: float = max((y1 - y0) * 0.5, 1.0)
    lx: float = cx + light_offset[0] * rx
    ly: float = cy + light_offset[1] * ry

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dist_shape: np.ndarray = np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2)
    dist_light: np.ndarray = np.sqrt(((xx - lx) / (rx * 1.15)) ** 2 + ((yy - ly) / (ry * 1.15)) ** 2)
    t: np.ndarray = np.clip(dist_light, 0.0, 1.0) ** 1.35

    # Anti-aliased boundary mask
    px_scale: float = 1.5 / min(rx, ry)
    alpha: np.ndarray = np.clip((1.0 - dist_shape) / max(px_scale, 0.01) + 0.5, 0.0, 1.0) * 255.0

    arr = np.zeros((h, w, 4), dtype=np.uint8)
    for ch in range(3):
        arr[:, :, ch] = np.clip(center_color[ch] * (1.0 - t) + edge_color[ch] * t, 0, 255).astype(np.uint8)
    arr[:, :, 3] = np.clip(alpha, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def _generate_cat04_sprites() -> dict[str, Image.Image]:
    """Generate Cat04 body, tail, hand, head (with deerstalker + gold monocle), and icon."""
    base_body = Image.open(os.path.join(ASSETS_DIR, "cat01_body.png")).convert("RGBA")
    base_tail = Image.open(os.path.join(ASSETS_DIR, "cat01_tail.png")).convert("RGBA")
    base_hand = Image.open(os.path.join(ASSETS_DIR, "cat01_hand.png")).convert("RGBA")
    base_head = Image.open(os.path.join(ASSETS_DIR, "cat01_head.png")).convert("RGBA")

    body = _recolor_fur_from_cat01(base_body)
    # Add subtle cream chest bib on body bottom-center (cat faces down in sprite space)
    bib_hi = Image.new("RGBA", (128 * SS, 128 * SS), (0, 0, 0, 0))
    bib_draw = ImageDraw.Draw(bib_hi)
    bib_draw.ellipse((46 * SS, 66 * SS, 82 * SS, 94 * SS), fill=(228, 224, 214, 95))
    bib = bib_hi.resize((128, 128), Image.Resampling.LANCZOS).filter(ImageFilter.GaussianBlur(2.0))
    # Mask chest bib strictly to opaque body interior
    body_alpha = body.split()[3]
    bib_arr = np.array(bib)
    bib_arr[:, :, 3] = (bib_arr[:, :, 3].astype(np.float32) * (np.array(body_alpha) / 255.0) ** 2).astype(np.uint8)
    body = Image.alpha_composite(body, Image.fromarray(bib_arr, "RGBA"))

    tail = _recolor_fur_from_cat01(base_tail)
    hand = _recolor_fur_from_cat01(base_hand)
    head_base = _recolor_fur_from_cat01(base_head)

    # Recolor pink nose to a deeper muted plum/coral so gold monocle stays hero accent
    ha = np.array(head_base, dtype=np.float32)
    is_nose = (ha[:, :, 0] > 165) & (ha[:, :, 1] < 110) & (ha[:, :, 2] > 105) & (ha[:, :, 3] > 80)
    ha[:, :, 0] = np.where(is_nose, 214, ha[:, :, 0])
    ha[:, :, 1] = np.where(is_nose, 128, ha[:, :, 1])
    ha[:, :, 2] = np.where(is_nose, 146, ha[:, :, 2])
    head_base = Image.fromarray(np.clip(ha, 0, 255).astype(np.uint8), "RGBA")

    # Supersampled overlay for deerstalker cap, inquisitive brow, and gold monocle + chain
    w, h = 128 * SS, 128 * SS
    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    # 1. Deerstalker cap (warm tweed tan/camel, sitting neatly above eyes at y=16..56)
    cap_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # Rear peak peeking slightly behind crown
    rear_brim = _draw_radial_shaded_ellipse(
        (w, h), (37 * SS, 14 * SS, 91 * SS, 34 * SS), (140, 102, 62), (76, 52, 30), (-0.1, -0.3)
    )
    cap_layer = Image.alpha_composite(cap_layer, rear_brim)

    # Side earflap hints (tucked neatly beside crown)
    flap_l = _draw_radial_shaded_ellipse(
        (w, h), (29 * SS, 30 * SS, 45 * SS, 52 * SS), (156, 114, 70), (88, 60, 34), (0.0, -0.2)
    )
    flap_r = _draw_radial_shaded_ellipse(
        (w, h), (83 * SS, 30 * SS, 99 * SS, 52 * SS), (156, 114, 70), (88, 60, 34), (0.0, -0.2)
    )
    cap_layer = Image.alpha_composite(cap_layer, flap_l)
    cap_layer = Image.alpha_composite(cap_layer, flap_r)

    # Main dome crown
    crown = _draw_radial_shaded_ellipse(
        (w, h), (34 * SS, 18 * SS, 94 * SS, 54 * SS), (196, 152, 98), (108, 76, 44), (-0.22, -0.28)
    )
    # Subtle tweed plaid criss-cross lines masked to crown alpha
    plaid = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pd = ImageDraw.Draw(plaid)
    for xoff in range(32 * SS, 96 * SS, 7 * SS):
        pd.line([(xoff, 16 * SS), (xoff - 6 * SS, 56 * SS)], fill=(78, 52, 28, 70), width=int(1.6 * SS))
        pd.line([(xoff - 6 * SS, 16 * SS), (xoff + 4 * SS, 56 * SS)], fill=(230, 194, 140, 45), width=int(1.0 * SS))
    for yoff in range(20 * SS, 54 * SS, 7 * SS):
        pd.line([(30 * SS, yoff), (98 * SS, yoff)], fill=(78, 52, 28, 60), width=int(1.4 * SS))
    crown_arr = np.array(crown)
    plaid_arr = np.array(plaid)
    plaid_arr[:, :, 3] = (plaid_arr[:, :, 3].astype(np.float32) * (crown_arr[:, :, 3] / 255.0)).astype(np.uint8)
    crown = Image.alpha_composite(crown, Image.fromarray(plaid_arr, "RGBA"))

    # Dark chocolate hat band + little top button
    band = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bd = ImageDraw.Draw(band)
    bd.rounded_rectangle((33 * SS, 42 * SS, 95 * SS, 50 * SS), radius=4 * SS, fill=(54, 38, 26, 235))
    band_arr = np.array(band)
    band_arr[:, :, 3] = (band_arr[:, :, 3].astype(np.float32) * (crown_arr[:, :, 3] / 255.0)).astype(np.uint8)
    crown = Image.alpha_composite(crown, Image.fromarray(band_arr, "RGBA"))

    # Front curved visor brim jutting slightly downward-forward (above eyes)
    front_brim = _draw_radial_shaded_ellipse(
        (w, h), (33 * SS, 45 * SS, 95 * SS, 60 * SS), (158, 118, 72), (82, 56, 32), (-0.15, -0.3)
    )
    cap_layer = Image.alpha_composite(cap_layer, crown)
    cap_layer = Image.alpha_composite(cap_layer, front_brim)

    # Tiny tweed button on cap apex
    cap_btn = _draw_radial_shaded_ellipse(
        (w, h), (60.5 * SS, 29 * SS, 67.5 * SS, 35 * SS), (146, 102, 58), (74, 48, 26), (-0.2, -0.2)
    )
    cap_layer = Image.alpha_composite(cap_layer, cap_btn)

    cap_down = cap_layer.resize((128, 128), Image.Resampling.LANCZOS)
    cap_down = _add_drop_shadow(cap_down, radius=3.0, alpha_scale=0.5, offset=(0, 3))

    # 2. Inquisitive raised eyebrow over left eye (viewer's left at x=49, y=70)
    od = ImageDraw.Draw(overlay)
    od.arc((41 * SS, 59 * SS, 57 * SS, 68 * SS), start=195, end=335, fill=(38, 42, 52, 235), width=int(2.2 * SS))

    # 3. Prominent Gold Monocle over right eye (viewer's right at x=78, y=70.3)
    mx, my = 78.0 * SS, 70.3 * SS
    mr = 11.2 * SS
    # Translucent sky-cyan glass tint inside lens
    od.ellipse((mx - mr, my - mr, mx + mr, my + mr), fill=(175, 235, 255, 68))
    # Crisp diagonal glare reflection across lens
    glint_poly = [
        (mx - 6.5 * SS, my - 3.5 * SS),
        (mx - 2.0 * SS, my - 7.5 * SS),
        (mx + 2.5 * SS, my - 7.0 * SS),
        (mx - 5.5 * SS, my + 1.0 * SS),
    ]
    od.polygon(glint_poly, fill=(255, 255, 255, 165))
    od.ellipse((mx + 2.5 * SS, my + 2.5 * SS, mx + 6.0 * SS, my + 5.8 * SS), fill=(255, 255, 255, 110))

    # Outer dark-gold shadow rim + bright gold beveled ring + specular rim dot
    od.ellipse((mx - mr - 1.2 * SS, my - mr - 0.5 * SS, mx + mr + 1.2 * SS, my + mr + 1.8 * SS), outline=(92, 62, 12, 180), width=int(3.2 * SS))
    od.ellipse((mx - mr, my - mr, mx + mr, my + mr), outline=(232, 184, 48, 255), width=int(2.8 * SS))
    od.arc((mx - mr + 0.4 * SS, my - mr + 0.4 * SS, mx + mr - 0.4 * SS, my + mr - 0.4 * SS), start=205, end=315, fill=(255, 238, 150, 230), width=int(1.4 * SS))

    # Small side lug & curving gold monocle chain trailing to cheek/collar
    lug_x, lug_y = mx + mr + 0.5 * SS, my + 1.5 * SS
    od.ellipse((lug_x - 2.0 * SS, lug_y - 2.0 * SS, lug_x + 2.0 * SS, lug_y + 2.0 * SS), fill=(235, 186, 52, 255), outline=(120, 82, 18, 255), width=int(0.8 * SS))
    chain_pts: list[tuple[float, float]] = []
    for i in range(11):
        u: float = i / 10.0
        cx_pt = lug_x + math.sin(u * math.pi) * 6.5 * SS - u * 4.5 * SS
        cy_pt = lug_y + u * 21.0 * SS
        chain_pts.append((cx_pt, cy_pt))
    od.line(chain_pts, fill=(140, 96, 22, 200), width=int(1.6 * SS))
    for cx_pt, cy_pt in chain_pts[1:]:
        od.ellipse((cx_pt - 1.2 * SS, cy_pt - 1.2 * SS, cx_pt + 1.2 * SS, cy_pt + 1.2 * SS), fill=(246, 204, 74, 255))

    overlay_down = overlay.resize((128, 128), Image.Resampling.LANCZOS)
    head = Image.alpha_composite(head_base, cap_down)
    head = Image.alpha_composite(head, overlay_down)

    # 4. Composite HUD icon matching Cat.tscn layout:
    # tail at center (64,64) offset (-39,0) rotated -90deg -> in cat01.png tail sits in upper-right!
    # Look at cat01_tail.png bbox=(57,2)..(126,45) and cat01.png bbox=(18,2)..(126,106) -> all parts align at (0,0) with paws at (47,89) and (80,89)!
    icon = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    icon = Image.alpha_composite(icon, tail)
    icon = Image.alpha_composite(icon, body)
    # Paste two paws underneath the head at matching Cat.tscn idle positions
    hand_rot_l = hand.rotate(-22, resample=Image.Resampling.BICUBIC, expand=True)
    hand_rot_r = hand.rotate(22, resample=Image.Resampling.BICUBIC, expand=True)
    icon.alpha_composite(hand_rot_l, (34, 78))
    icon.alpha_composite(hand_rot_r, (64, 78))
    icon = Image.alpha_composite(icon, head)

    return {
        "cat04_body.png": body,
        "cat04_tail.png": tail,
        "cat04_hand.png": hand,
        "cat04_head.png": head,
        "cat04.png": icon,
    }


def _generate_detective_props() -> dict[str, Image.Image]:
    """Generate magnifying_glass.png, monocle_icon.png, clue_glint.png, reveal_mark.png."""
    # 1. Magnifying glass (64x64)
    mw, mh = 64 * SS, 64 * SS
    mag = Image.new("RGBA", (mw, mh), (0, 0, 0, 0))
    md = ImageDraw.Draw(mag)
    # Wooden handle bottom-left to center
    md.line([(12 * SS, 52 * SS), (27 * SS, 37 * SS)], fill=(122, 68, 30, 255), width=int(6.8 * SS))
    md.line([(13 * SS, 51 * SS), (26 * SS, 38 * SS)], fill=(176, 108, 52, 255), width=int(3.6 * SS))
    md.ellipse((8.6 * SS, 48.6 * SS, 15.4 * SS, 55.4 * SS), fill=(122, 68, 30, 255))
    # Brass ferrule
    md.line([(24 * SS, 40 * SS), (29 * SS, 35 * SS)], fill=(215, 168, 44, 255), width=int(7.2 * SS))
    # Lens glass + glare + gold rim
    lx, ly, lr = 38 * SS, 26 * SS, 16 * SS
    md.ellipse((lx - lr, ly - lr, lx + lr, ly + lr), fill=(170, 232, 252, 165))
    md.polygon(
        [
            (lx - 9 * SS, ly - 5 * SS),
            (lx - 2 * SS, ly - 11 * SS),
            (lx + 4 * SS, ly - 10 * SS),
            (lx - 7 * SS, ly + 2 * SS),
        ],
        fill=(255, 255, 255, 200),
    )
    md.ellipse((lx - lr, ly - lr, lx + lr, ly + lr), outline=(228, 178, 42, 255), width=int(4.4 * SS))
    md.arc((lx - lr + 1 * SS, ly - lr + 1 * SS, lx + lr - 1 * SS, ly + lr - 1 * SS), start=200, end=325, fill=(255, 242, 165, 240), width=int(1.8 * SS))
    mag_down = _add_drop_shadow(mag.resize((64, 64), Image.Resampling.LANCZOS), radius=2.2, alpha_scale=0.45, offset=(0, 2))

    # 2. Monocle icon (64x64) for Up1 Tier 2
    mon = Image.new("RGBA", (mw, mh), (0, 0, 0, 0))
    mond = ImageDraw.Draw(mon)
    ox, oy, orad = 28 * SS, 26 * SS, 17 * SS
    mond.ellipse((ox - orad, oy - orad, ox + orad, oy + orad), fill=(165, 230, 255, 150))
    mond.polygon(
        [
            (ox - 10 * SS, oy - 5 * SS),
            (ox - 2 * SS, oy - 12 * SS),
            (ox + 5 * SS, oy - 11 * SS),
            (ox - 8 * SS, oy + 3 * SS),
        ],
        fill=(255, 255, 255, 210),
    )
    mond.ellipse((ox + 4 * SS, oy + 4 * SS, ox + 10 * SS, oy + 9 * SS), fill=(255, 255, 255, 140))
    mond.ellipse((ox - orad, oy - orad, ox + orad, oy + orad), outline=(232, 182, 46, 255), width=int(4.2 * SS))
    mond.arc((ox - orad + 1 * SS, oy - orad + 1 * SS, ox + orad - 1 * SS, oy + orad - 1 * SS), start=195, end=320, fill=(255, 244, 175, 230), width=int(1.8 * SS))
    # Lug + gold bead chain
    mond.ellipse((ox + orad - 1 * SS, oy - 2 * SS, ox + orad + 5 * SS, oy + 4 * SS), fill=(238, 190, 56, 255))
    pts: list[tuple[float, float]] = []
    for i in range(11):
        u: float = i / 10.0
        pts.append((ox + orad + 3 * SS + math.sin(u * math.pi * 1.1) * 7 * SS - u * 4 * SS, oy + 2 * SS + u * 27 * SS))
    mond.line(pts, fill=(140, 96, 24, 210), width=int(2.2 * SS))
    for px, py in pts:
        mond.ellipse((px - 2.0 * SS, py - 2.0 * SS, px + 2.0 * SS, py + 2.0 * SS), fill=(248, 206, 76, 255))
    mon_down = _add_drop_shadow(mon.resize((64, 64), Image.Resampling.LANCZOS), radius=2.2, alpha_scale=0.45, offset=(0, 2))

    # 3. Clue glint starburst (64x64) for BulletGlint & Up2 Tier 2
    yy, xx = np.mgrid[0:64, 0:64].astype(np.float32)
    dx: np.ndarray = (xx - 31.5) / 30.0
    dy: np.ndarray = (yy - 31.5) / 30.0
    r_dist: np.ndarray = np.sqrt(dx * dx + dy * dy)
    # 4-point crisp star flare + soft radial glow
    flare_h: np.ndarray = np.exp(-np.abs(dy) * 14.0) * np.exp(-np.abs(dx) * 3.0)
    flare_v: np.ndarray = np.exp(-np.abs(dx) * 14.0) * np.exp(-np.abs(dy) * 3.0)
    core: np.ndarray = np.exp(-(r_dist * 3.2) ** 2)
    halo: np.ndarray = np.exp(-(r_dist * 1.7) ** 2) * 0.45
    intensity: np.ndarray = np.clip(flare_h + flare_v + core + halo, 0.0, 1.0)
    glint_arr = np.zeros((64, 64, 4), dtype=np.uint8)
    glint_arr[:, :, 0] = 255
    glint_arr[:, :, 1] = np.clip(210 + 45 * core, 0, 255).astype(np.uint8)
    glint_arr[:, :, 2] = np.clip(75 + 175 * (core ** 1.4), 0, 255).astype(np.uint8)
    glint_arr[:, :, 3] = np.clip(intensity * 255.0, 0, 255).astype(np.uint8)
    glint = Image.fromarray(glint_arr, "RGBA")

    # 4. Reveal "!" badge (48x48)
    rw, rh = 48 * SS, 48 * SS
    rev = Image.new("RGBA", (rw, rh), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rev)
    # Soft dark-gold circular badge
    rd.ellipse((8 * SS, 8 * SS, 40 * SS, 40 * SS), fill=(42, 30, 12, 225), outline=(255, 214, 68, 255), width=int(2.6 * SS))
    # Bold exclamation bar + dot
    rd.polygon(
        [(20.5 * SS, 13 * SS), (27.5 * SS, 13 * SS), (26.0 * SS, 27.5 * SS), (22.0 * SS, 27.5 * SS)],
        fill=(255, 226, 74, 255),
    )
    rd.ellipse((21.2 * SS, 30.2 * SS, 26.8 * SS, 35.8 * SS), fill=(255, 226, 74, 255))
    rev_down = _add_drop_shadow(rev.resize((48, 48), Image.Resampling.LANCZOS), radius=1.8, alpha_scale=0.5, offset=(0, 1))

    return {
        "magnifying_glass.png": mag_down,
        "monocle_icon.png": mon_down,
        "clue_glint.png": glint,
        "reveal_mark.png": rev_down,
    }


def _generate_burrow_rodent_sprites() -> dict[str, Image.Image]:
    """Generate mouse02_body.png (89x60), mouse02_tail.png (64x24), mouse02_mound.png (89x60), dirt_clod.png (24x24)."""
    # 1. Recolor mouse01_body into earthy mole-brown fur + add cute digging claws & pink mole snout
    m_body = Image.open(os.path.join(ASSETS_DIR, "mouse01_body.png")).convert("RGBA")
    mb = np.array(m_body, dtype=np.float32)
    r, g, b, a = mb[:, :, 0], mb[:, :, 1], mb[:, :, 2], mb[:, :, 3]
    is_red_eye = (r > 140) & (g < 85) & (b < 85) & (a > 60)
    is_body = (~is_red_eye) & (a > 10)
    lum: np.ndarray = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
    # Warm earthy mole-brown palette with slightly greenish-taupe ears preserved subtly
    is_ear_tint = (g > r + 4.0) & (lum < 0.72)
    t: np.ndarray = np.clip((lum - 0.15) / 0.75, 0.0, 1.0)
    br_r: np.ndarray = np.where(is_ear_tint, 78.0 + t * 55.0, 68.0 + t * 84.0)
    br_g: np.ndarray = np.where(is_ear_tint, 62.0 + t * 44.0, 48.0 + t * 62.0)
    br_b: np.ndarray = np.where(is_ear_tint, 52.0 + t * 38.0, 36.0 + t * 48.0)
    mb[:, :, 0] = np.where(is_body, br_r, np.where(is_red_eye, 24, r))
    mb[:, :, 1] = np.where(is_body, br_g, np.where(is_red_eye, 18, g))
    mb[:, :, 2] = np.where(is_body, br_b, np.where(is_red_eye, 16, b))
    body_brown = Image.fromarray(np.clip(mb, 0, 255).astype(np.uint8), "RGBA")

    # Add lighter tan dorsal stripe, pink mole snout, white eye glints, and digging claws
    mw, mh = 89 * SS, 60 * SS
    feat = Image.new("RGBA", (mw, mh), (0, 0, 0, 0))
    fd = ImageDraw.Draw(feat)
    # Soft tan racing stripe along back
    fd.ellipse((20 * SS, 25 * SS, 52 * SS, 35 * SS), fill=(182, 146, 108, 120))
    # Front digging forepaws + 3 cream claws flanking cheeks
    for cy_paw, sign in ((16.5 * SS, -1), (43.5 * SS, 1)):
        fd.ellipse((53 * SS, cy_paw - 4.0 * SS, 66 * SS, cy_paw + 4.0 * SS), fill=(176, 122, 104, 245))
        for k in (-1, 0, 1):
            tip_x = (67 + (1 - abs(k)) * 2.5) * SS
            tip_y = cy_paw + (k * 2.4 + sign * 0.6) * SS
            fd.polygon(
                [(63 * SS, cy_paw + (k * 1.8 - 0.9) * SS), (tip_x, tip_y), (63 * SS, cy_paw + (k * 1.8 + 0.9) * SS)],
                fill=(238, 224, 198, 255),
            )
    # Cute rosy-pink mole snout at nose tip (x~75, y=30)
    fd.ellipse((72.5 * SS, 26.5 * SS, 78.8 * SS, 33.5 * SS), fill=(226, 134, 144, 255))
    fd.ellipse((74.5 * SS, 28.0 * SS, 77.0 * SS, 30.2 * SS), fill=(250, 196, 202, 210))
    # Tiny squinting eye glints
    fd.ellipse((65.2 * SS, 25.4 * SS, 66.8 * SS, 27.0 * SS), fill=(255, 255, 255, 220))
    fd.ellipse((65.2 * SS, 32.8 * SS, 66.8 * SS, 34.4 * SS), fill=(255, 255, 255, 220))
    body_final = Image.alpha_composite(body_brown, feat.resize((89, 60), Image.Resampling.LANCZOS))

    # 2. Stubby tapered dusty-pink mole tail (64x24) anchored on right edge (x=58)
    tw, th = 64 * SS, 24 * SS
    tail_hi = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    yy_t, xx_t = np.mgrid[0:th, 0:tw].astype(np.float32)
    # Taper radius from 5.2px at base (x=57) down to 2.2px at rounded tip (x=31)
    x_px: np.ndarray = xx_t / float(SS)
    y_px: np.ndarray = yy_t / float(SS)
    u_tail: np.ndarray = np.clip((57.0 - x_px) / 26.0, 0.0, 1.0)
    half_h: np.ndarray = 5.2 * (1.0 - 0.58 * u_tail)
    in_x: np.ndarray = (x_px >= 31.0) & (x_px <= 57.5)
    # Signed distance inside tapered capsule
    dist_y: np.ndarray = np.abs(y_px - 11.5) / np.maximum(half_h, 0.5)
    tip_d: np.ndarray = np.sqrt(((x_px - 31.0) / 2.6) ** 2 + ((y_px - 11.5) / 2.2) ** 2)
    tail_mask: np.ndarray = np.where(x_px < 31.0, np.clip(1.2 - tip_d, 0.0, 1.0), np.where(x_px <= 57.5, np.clip((1.0 - dist_y) * 3.5 + 0.5, 0.0, 1.0), np.clip(1.0 - (x_px - 57.5) * 1.5, 0.0, 1.0)))
    # Cylinder lighting: lighter top-center, darker edges & base
    shade: np.ndarray = np.clip(1.0 - 0.45 * (dist_y ** 1.6) - 0.15 * (1.0 - u_tail), 0.35, 1.0)
    t_arr = np.zeros((th, tw, 4), dtype=np.uint8)
    t_arr[:, :, 0] = np.clip(218 * shade, 0, 255).astype(np.uint8)
    t_arr[:, :, 1] = np.clip(142 * shade, 0, 255).astype(np.uint8)
    t_arr[:, :, 2] = np.clip(146 * shade, 0, 255).astype(np.uint8)
    t_arr[:, :, 3] = np.clip(tail_mask * 255.0, 0, 255).astype(np.uint8)
    tail_hi = Image.fromarray(t_arr, "RGBA")
    tail_final = _add_drop_shadow(tail_hi.resize((64, 24), Image.Resampling.LANCZOS), radius=2.0, alpha_scale=0.45, offset=(0, 1))

    # 3. Burrowing dirt mound (89x60) — lumpy sculpted earthen heap pushed up from ground
    mound_hi = Image.new("RGBA", (mw, mh), (0, 0, 0, 0))
    lobes = [
        ((10 * SS, 18 * SS, 36 * SS, 42 * SS), (126, 86, 48), (62, 38, 18), (-0.15, -0.2)),
        ((20 * SS, 10 * SS, 48 * SS, 36 * SS), (144, 98, 56), (72, 46, 22), (-0.15, -0.25)),
        ((18 * SS, 24 * SS, 46 * SS, 49 * SS), (138, 94, 52), (68, 42, 20), (-0.1, -0.2)),
        ((34 * SS, 8 * SS, 64 * SS, 38 * SS), (162, 114, 68), (82, 52, 26), (-0.2, -0.25)),
        ((34 * SS, 22 * SS, 64 * SS, 50 * SS), (156, 110, 64), (78, 48, 24), (-0.15, -0.2)),
        ((50 * SS, 13 * SS, 78 * SS, 42 * SS), (150, 104, 60), (74, 46, 22), (-0.1, -0.2)),
        ((54 * SS, 22 * SS, 80 * SS, 45 * SS), (140, 96, 54), (68, 42, 20), (-0.1, -0.2)),
        ((28 * SS, 16 * SS, 58 * SS, 42 * SS), (178, 128, 78), (94, 60, 32), (-0.2, -0.25)),
        ((46 * SS, 19 * SS, 72 * SS, 40 * SS), (182, 134, 82), (98, 64, 34), (-0.2, -0.25)),
    ]
    for bbox, c_hi, c_lo, loff in lobes:
        lobe_img = _draw_radial_shaded_ellipse((mw, mh), bbox, c_hi, c_lo, loff)
        mound_hi = Image.alpha_composite(mound_hi, lobe_img)

    # Scattered rim dirt crumbs so edges look freshly dug & broken up
    rim_crumbs = [
        ((7 * SS, 27 * SS, 14 * SS, 34 * SS), (136, 92, 52), (66, 40, 18)),
        ((14 * SS, 39 * SS, 22 * SS, 47 * SS), (144, 98, 56), (72, 44, 22)),
        ((69 * SS, 12 * SS, 77 * SS, 20 * SS), (154, 108, 64), (78, 48, 24)),
        ((74 * SS, 34 * SS, 82 * SS, 42 * SS), (148, 102, 58), (74, 46, 22)),
        ((58 * SS, 42 * SS, 67 * SS, 50 * SS), (142, 96, 54), (70, 44, 20)),
        ((38 * SS, 19 * SS, 50 * SS, 29 * SS), (190, 142, 90), (112, 74, 40)),
        ((24 * SS, 24 * SS, 36 * SS, 35 * SS), (174, 126, 76), (96, 62, 32)),
        ((50 * SS, 24 * SS, 62 * SS, 35 * SS), (180, 132, 80), (100, 66, 34)),
    ]
    for bbox, c_hi, c_lo in rim_crumbs:
        clod_lump = _draw_radial_shaded_ellipse((mw, mh), bbox, c_hi, c_lo, (-0.25, -0.25))
        mound_hi = Image.alpha_composite(mound_hi, clod_lump)

    # Fine gravel specks along mound surface
    md = ImageDraw.Draw(mound_hi)
    specks = [
        (22 * SS, 18 * SS, 1.4 * SS, (72, 46, 24, 210)),
        (45 * SS, 22 * SS, 1.6 * SS, (206, 162, 108, 200)),
        (48 * SS, 34 * SS, 1.5 * SS, (68, 44, 22, 210)),
        (66 * SS, 25 * SS, 1.3 * SS, (210, 166, 112, 200)),
        (33 * SS, 31 * SS, 1.4 * SS, (202, 158, 104, 190)),
        (56 * SS, 37 * SS, 1.5 * SS, (70, 44, 22, 200)),
    ]
    for px, py, pr, pcol in specks:
        md.ellipse((px - pr, py - pr, px + pr, py + pr), fill=pcol)

    mound_final = _add_drop_shadow(mound_hi.resize((89, 60), Image.Resampling.LANCZOS), radius=3.5, alpha_scale=0.55, offset=(0, 2))

    # 4. Dirt clod particle (24x24)
    clod_hi = _draw_radial_shaded_ellipse(
        (24 * SS, 24 * SS), (3 * SS, 4 * SS, 21 * SS, 20 * SS), (156, 110, 66), (76, 50, 28), (-0.25, -0.25)
    )
    clod_final = clod_hi.resize((24, 24), Image.Resampling.LANCZOS)

    return {
        "mouse02_body.png": body_final,
        "mouse02_tail.png": tail_final,
        "mouse02_mound.png": mound_final,
        "dirt_clod.png": clod_final,
    }


def main() -> None:
    os.makedirs(ASSETS_DIR, exist_ok=True)
    generated: dict[str, Image.Image] = {}
    generated.update(_generate_cat04_sprites())
    generated.update(_generate_detective_props())
    generated.update(_generate_burrow_rodent_sprites())
    for filename, img in generated.items():
        out_path = os.path.join(ASSETS_DIR, filename)
        img.save(out_path, "PNG")
        print(f"wrote {out_path} ({img.size[0]}x{img.size[1]})")


if __name__ == "__main__":
    main()
