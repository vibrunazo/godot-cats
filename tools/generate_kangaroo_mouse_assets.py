"""Generate style-matched top-down PNG sprites for the Hopping Kangaroo Mouse (Jerboa).

Run from the repository root:
    python tools/generate_kangaroo_mouse_assets.py
"""

from __future__ import annotations

import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ASSETS_DIR: str = "assets"
SS: int = 4  # 4x supersampling for crisp anti-aliased shapes


def _add_drop_shadow(
    img: Image.Image,
    radius: float = 2.8,
    alpha_scale: float = 0.35,
    offset: tuple[int, int] = (0, 1),
) -> Image.Image:
    """Apply a subtle soft drop shadow matching the game's top-down sprites."""
    alpha: Image.Image = img.split()[3]
    shadow_alpha: Image.Image = alpha.point(lambda p: int(p * alpha_scale))
    shadow_alpha = shadow_alpha.filter(ImageFilter.GaussianBlur(radius=radius))
    shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    black = Image.new("RGBA", img.size, (26, 18, 10, 255))
    shadow.paste(black, offset, shadow_alpha)
    return Image.alpha_composite(shadow, img)


def _draw_radial_shaded_ellipse(
    size: tuple[int, int],
    bbox: tuple[float, float, float, float],
    center_color: tuple[int, int, int],
    edge_color: tuple[int, int, int],
    light_offset: tuple[float, float] = (-0.18, -0.22),
) -> Image.Image:
    """Create a smooth radially-shaded ellipse matching the project's soft shading."""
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

    px_scale: float = 1.5 / min(rx, ry)
    alpha: np.ndarray = np.clip((1.0 - dist_shape) / max(px_scale, 0.01) + 0.5, 0.0, 1.0) * 255.0

    arr = np.zeros((h, w, 4), dtype=np.uint8)
    for ch in range(3):
        arr[:, :, ch] = np.clip(center_color[ch] * (1.0 - t) + edge_color[ch] * t, 0, 255).astype(np.uint8)
    arr[:, :, 3] = np.clip(alpha, 0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def _generate_kangaroo_body() -> Image.Image:
    """Generate mouse03_body.png (96x68, facing +X): sandy-gold jerboa with long hind feet & big black eyes."""
    w, h = 96 * SS, 68 * SS
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas)

    # 1. Long slender springy hind legs & 3-toed feet peeking out beside haunches
    leg_col = (224, 198, 152, 255)
    leg_shade = (156, 122, 76, 255)
    foot_hi = (242, 224, 186, 255)
    feet_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    feet_draw = ImageDraw.Draw(feet_layer)
    for sign in (-1, 1):
        # Long slender hind foot extending outward & slightly forward (iconic jerboa jumping stance)
        ankle_x, ankle_y = 26.0 * SS, (34.0 + sign * 15.0) * SS
        mid_x, mid_y = 42.0 * SS, (34.0 + sign * 23.0) * SS
        foot_x, foot_y = 56.0 * SS, (34.0 + sign * 25.5) * SS
        feet_draw.line([(ankle_x, ankle_y), (mid_x, mid_y), (foot_x, foot_y)], fill=leg_shade, width=int(4.4 * SS), joint="curve")
        feet_draw.line([(ankle_x, ankle_y), (mid_x, mid_y), (foot_x, foot_y)], fill=leg_col, width=int(2.6 * SS), joint="curve")
        # Three slender splayed toes at tip
        for k, ang_off in ((-1, -3.2), (0, 0.0), (1, 3.2)):
            tx = foot_x + (7.5 - abs(k) * 1.6) * SS
            ty = foot_y + (ang_off + sign * 1.4) * SS
            feet_draw.line([(foot_x, foot_y), (tx, ty)], fill=leg_shade, width=int(2.5 * SS))
            feet_draw.line([(foot_x, foot_y), (tx, ty)], fill=foot_hi, width=int(1.4 * SS))
    canvas = Image.alpha_composite(canvas, feet_layer)

    for sign in (-1, 1):
        cy_hip = (34.0 + sign * 13.0) * SS
        thigh_y0 = (cy_hip - 5.5 * SS) if sign < 0 else (cy_hip - 3.0 * SS)
        thigh_y1 = (cy_hip + 3.0 * SS) if sign < 0 else (cy_hip + 5.5 * SS)
        thigh = _draw_radial_shaded_ellipse(
            (w, h), (18 * SS, thigh_y0, 42 * SS, thigh_y1), (232, 206, 162), (172, 138, 88), (-0.1, -0.15 * sign)
        )
        canvas = Image.alpha_composite(canvas, thigh)

    # 2. Compact teardrop body (warm sandy-gold back with creamy-white flanks)
    body_flanks = _draw_radial_shaded_ellipse(
        (w, h), (16 * SS, 18 * SS, 64 * SS, 50 * SS), (240, 224, 192), (186, 152, 102), (-0.1, -0.15)
    )
    canvas = Image.alpha_composite(canvas, body_flanks)

    # Sandy-ochre saddle across upper back (matching photo's golden-tan dorsal coat)
    dorsal = _draw_radial_shaded_ellipse(
        (w, h), (20 * SS, 21.5 * SS, 58 * SS, 46.5 * SS), (228, 178, 108), (176, 126, 68), (-0.15, -0.2)
    )
    dorsal_arr = np.array(dorsal)
    dorsal_arr[:, :, 3] = (dorsal_arr[:, :, 3].astype(np.float32) * 0.88).astype(np.uint8)
    canvas = Image.alpha_composite(canvas, Image.fromarray(dorsal_arr, "RGBA"))

    # Soft creamy-white haunch highlight tufts
    for sign in (-1, 1):
        haunch_y = 34.0 + sign * 8.5
        tuft = _draw_radial_shaded_ellipse(
            (w, h), (24 * SS, (haunch_y - 5.5) * SS, 44 * SS, (haunch_y + 5.5) * SS),
            (246, 236, 214), (212, 184, 138), (0.0, -0.15)
        )
        t_arr = np.array(tuft)
        t_arr[:, :, 3] = (t_arr[:, :, 3].astype(np.float32) * 0.65).astype(np.uint8)
        canvas = Image.alpha_composite(canvas, Image.fromarray(t_arr, "RGBA"))

    # 3. Large rounded pale-cream jerboa ears (distinctive big ears!)
    for sign in (-1, 1):
        ey = 34.0 + sign * 12.2
        ear_outer = _draw_radial_shaded_ellipse(
            (w, h), (51 * SS, (ey - 8.2) * SS, 70 * SS, (ey + 8.2) * SS),
            (242, 228, 198), (178, 152, 114), (-0.15, -0.2 * sign)
        )
        ear_inner = _draw_radial_shaded_ellipse(
            (w, h), (54 * SS, (ey - 5.2) * SS, 67 * SS, (ey + 5.2) * SS),
            (238, 196, 178), (206, 166, 144), (0.0, 0.0)
        )
        canvas = Image.alpha_composite(canvas, ear_outer)
        canvas = Image.alpha_composite(canvas, ear_inner)

    # 4. Rounded jerboa head (broader forehead, short delicate snout)
    head = _draw_radial_shaded_ellipse(
        (w, h), (57 * SS, 21.5 * SS, 85 * SS, 46.5 * SS),
        (244, 226, 188), (192, 154, 102), (-0.15, -0.2)
    )
    canvas = Image.alpha_composite(canvas, head)

    # Warm golden forehead patch
    forehead = _draw_radial_shaded_ellipse(
        (w, h), (60 * SS, 26 * SS, 77 * SS, 42 * SS),
        (232, 184, 116), (202, 152, 88), (-0.15, -0.2)
    )
    f_arr = np.array(forehead)
    f_arr[:, :, 3] = (f_arr[:, :, 3].astype(np.float32) * 0.68).astype(np.uint8)
    canvas = Image.alpha_composite(canvas, Image.fromarray(f_arr, "RGBA"))

    # 5. Cute facial details: large glossy jet-black jerboa eyes, delicate pink nose, pale whiskers
    feat = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fd = ImageDraw.Draw(feat)
    # Fine light whiskers
    for sign in (-1, 1):
        for k, ang in ((-1, -4.0), (0, 0.0), (1, 4.0)):
            fd.line(
                [(79 * SS, (34 + sign * 3.0) * SS), (89 * SS, (34 + sign * 11.5 + ang) * SS)],
                fill=(235, 224, 200, 180),
                width=int(0.9 * SS),
            )
    # Large glossy black eyes (bigger than lab mouse!)
    for sign in (-1, 1):
        ex, ey = 71.5 * SS, (34.0 + sign * 6.0) * SS
        fd.ellipse((ex - 3.6 * SS, ey - 3.1 * SS, ex + 3.6 * SS, ey + 3.1 * SS), fill=(18, 14, 12, 255))
        # Bright specular highlight
        fd.ellipse((ex + 0.3 * SS, ey - 1.9 * SS, ex + 2.2 * SS, ey - 0.1 * SS), fill=(255, 255, 255, 235))
        fd.ellipse((ex - 1.7 * SS, ey + 0.6 * SS, ex - 0.7 * SS, ey + 1.6 * SS), fill=(255, 255, 255, 140))

    # Small soft rosy-peach nose tip
    fd.ellipse((81.5 * SS, 31.8 * SS, 86.2 * SS, 36.2 * SS), fill=(234, 166, 164, 255))
    fd.ellipse((83.2 * SS, 32.8 * SS, 85.0 * SS, 34.4 * SS), fill=(252, 212, 210, 220))

    canvas = Image.alpha_composite(canvas, feat)
    down = canvas.resize((96, 68), Image.Resampling.LANCZOS)
    return _add_drop_shadow(down, radius=2.2, alpha_scale=0.35, offset=(0, 1))


def _generate_kangaroo_tail() -> Image.Image:
    """Generate mouse03_tail.png (96x28): long slender cream-tan jerboa tail with fluffy tuft at left tip."""
    w, h = 96 * SS, 28 * SS
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x_px: np.ndarray = xx / float(SS)
    y_px: np.ndarray = yy / float(SS)

    # Slender tail shaft from x=18 (tuft base) to x=88 (attaches to rump)
    u: np.ndarray = np.clip((88.0 - x_px) / 70.0, 0.0, 1.0)
    half_h: np.ndarray = 3.2 * (1.0 - 0.45 * u)
    dist_y: np.ndarray = np.abs(y_px - 14.0) / np.maximum(half_h, 0.5)
    shaft_mask: np.ndarray = np.where(
        (x_px >= 18.0) & (x_px <= 88.5),
        np.clip((1.0 - dist_y) * 3.5 + 0.5, 0.0, 1.0),
        0.0,
    )
    # Softly fade attachment cut edge at x>87
    shaft_mask = np.where(x_px > 87.0, shaft_mask * np.clip(1.0 - (x_px - 87.0) / 1.5, 0.0, 1.0), shaft_mask)
    shade: np.ndarray = np.clip(1.0 - 0.38 * (dist_y ** 1.5), 0.45, 1.0)
    s_arr = np.zeros((h, w, 4), dtype=np.uint8)
    s_arr[:, :, 0] = np.clip(236 * shade, 0, 255).astype(np.uint8)
    s_arr[:, :, 1] = np.clip(212 * shade, 0, 255).astype(np.uint8)
    s_arr[:, :, 2] = np.clip(164 * shade, 0, 255).astype(np.uint8)
    s_arr[:, :, 3] = np.clip(shaft_mask * 255.0, 0, 255).astype(np.uint8)
    canvas = Image.alpha_composite(canvas, Image.fromarray(s_arr, "RGBA"))

    # Fluffy golden-tan / cream jerboa tail tuft at left tip (x=4..24)
    tuft_dark = _draw_radial_shaded_ellipse(
        (w, h), (7 * SS, 8.5 * SS, 25 * SS, 19.5 * SS), (218, 174, 108), (156, 114, 64), (0.15, -0.2)
    )
    tuft_tip = _draw_radial_shaded_ellipse(
        (w, h), (4 * SS, 10.0 * SS, 19 * SS, 18.0 * SS), (248, 238, 214), (218, 188, 134), (0.1, -0.2)
    )
    canvas = Image.alpha_composite(canvas, tuft_dark)
    canvas = Image.alpha_composite(canvas, tuft_tip)

    # Fine wispy feather lines at the very left tip of the tuft
    td = ImageDraw.Draw(canvas)
    for dy_w, x_tip in ((-2.8, 3.0), (0.0, 2.0), (2.8, 3.2)):
        td.line([(16 * SS, 14 * SS), (x_tip * SS, (14.0 + dy_w) * SS)], fill=(246, 236, 206, 220), width=int(1.6 * SS))

    down = canvas.resize((96, 28), Image.Resampling.LANCZOS)
    return _add_drop_shadow(down, radius=1.8, alpha_scale=0.35, offset=(0, 1))


def _generate_ground_shadow() -> Image.Image:
    """Generate mouse03_shadow.png (76x44): soft elliptical ground shadow for top-down jump height cue."""
    w, h = 76, 44
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx: np.ndarray = (xx - 37.5) / 28.0
    dy: np.ndarray = (yy - 21.5) / 14.0
    r2: np.ndarray = dx * dx + dy * dy
    alpha: np.ndarray = np.clip(np.exp(-r2 * 1.9) * 210.0, 0.0, 210.0)
    alpha = np.where(r2 > 1.4, 0.0, alpha)
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[:, :, 0] = 16
    arr[:, :, 1] = 12
    arr[:, :, 2] = 8
    arr[:, :, 3] = alpha.astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


def main() -> None:
    os.makedirs(ASSETS_DIR, exist_ok=True)
    outputs: dict[str, Image.Image] = {
        "mouse03_body.png": _generate_kangaroo_body(),
        "mouse03_tail.png": _generate_kangaroo_tail(),
        "mouse03_shadow.png": _generate_ground_shadow(),
    }
    for name, img in outputs.items():
        path = os.path.join(ASSETS_DIR, name)
        img.save(path, "PNG")
        print(f"wrote {path} ({img.size[0]}x{img.size[1]})")


if __name__ == "__main__":
    main()
