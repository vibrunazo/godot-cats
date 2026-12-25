"""Put the level map together as a mock-up, the way the game's screen could show it.

    python tools/affinity/build.py level_map --preview      # draws the pictures into the working folder
    python tools/map_art/mock_map.py <folder with map_*.png> <output folder>

Writes the plain picture, and a phone and a tablet screen of a player who has reached level 4. Positions are in units
of the game's 1664x768 screen, as in `tools/affinity/level_map.js`.
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
K = 1.5
STOPS = [(236, 880), (552, 926), (872, 866), (1196, 926), (1520, 872), (1560, 556), (1222, 516), (884, 566), (560, 522), (250, 566)]
PLACES = ["01_garden", "02_farm", "03_temple", "04_site", "05_diner", "06_manor", "07_theater", "08_lodge", "09_harbor", "10_agency"]
# The cat that joins on each job.
CATS = [["cat01", "cat02"], ["cat03"], ["cat07"], ["cat09"], ["cat05"], ["cat04"], ["cat08"], ["cat06"], ["cat10"], []]
STARS = [3, 2, 3]
FRONT = 40  # how far a place's front edge is above its stop


def sprite(name: str, size: float) -> Image.Image:
    image = Image.open(ROOT / "assets" / f"{name}.png").convert("RGBA")
    return image.resize((round(size * K), round(size * K)), Image.LANCZOS)


def put(sheet: Image.Image, image: Image.Image, x: float, y: float) -> None:
    """Centers an image on x, y."""
    sheet.alpha_composite(image, (round(x * K - image.width / 2), round(y * K - image.height / 2)))


def text(sheet: Image.Image, words: str, x: float, y: float, size: float, font: str, fill: str, anchor: str = "mm") -> None:
    face = ImageFont.truetype(str(ROOT / "assets" / "fonts" / font), round(size * K))
    ImageDraw.Draw(sheet).text((x * K, y * K), words, font=face, fill=fill, anchor=anchor, stroke_width=round(2.5 * K), stroke_fill="#1c1420")


def main() -> int:
    parts, out = Path(sys.argv[1]), Path(sys.argv[2])
    load = lambda name: Image.open(parts / f"map_{name}.png").convert("RGBA")
    sheet = load("ground")
    for i in sorted(range(len(PLACES)), key=lambda n: STOPS[n][1]):
        x, y = STOPS[i]
        sheet.alpha_composite(load(PLACES[i]), (round((x - 170) * K), round((y - FRONT - 236) * K)))
    sheet.convert("RGB").save(out / "map_plain.png")

    reached = len(STARS)
    for i, (x, y) in enumerate(STOPS):
        open_ = i <= reached
        for n, cat in enumerate(CATS[i]):
            face = sprite(cat, 74)
            if not open_:
                face = Image.composite(Image.new("RGBA", face.size, "#171524"), Image.new("RGBA", face.size), face.getchannel("A").point(lambda a: 255 if a > 150 else a // 2))
            put(sheet, face, x + 64 + n * 50, y - 12)
        put(sheet, load("stop" if open_ else "stop_locked"), x, y + 2)
        if open_:
            text(sheet, str(i + 1), x, y, 30, "PermanentMarker-Regular.ttf", "#fff4d6")
            for n in range(3):
                put(sheet, sprite("star" if i < reached and n < STARS[i] else "star_empty", 28), x + (n - 1) * 25, y + 43 - (4 if n != 1 else 0))
        else:
            put(sheet, sprite("lock", 34), x, y - 1)
    x, y = STOPS[reached]
    put(sheet, load("van"), x - 88, y - 2)

    for name, width, height in [("phone", 1664, 768), ("tablet", 1664, 1040)]:
        left, top = (sheet.width / K - width) / 2, (sheet.height / K - height) / 2
        screen = sheet.crop((round(left * K), round(top * K), round((left + width) * K), round((top + height) * K)))
        text(screen, "<- Voltar", 34, 44, 38, "Merienda-Regular.ttf", "#f0f0f0", "lm")
        put(screen, sprite("star", 44), width - 150, 42)
        text(screen, f"{sum(STARS)}/30", width - 122, 44, 34, "Merienda-Regular.ttf", "#ffe08a", "lm")
        screen.convert("RGB").save(out / f"map_{name}.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
