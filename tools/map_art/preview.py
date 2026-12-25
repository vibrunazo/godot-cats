"""Build the complete level map preview without installing sprites or changing the design library.

    python tools/map_art/preview.py

Uses the tiles in textures/. Run textures/generate.py first if changing their recipes.
"""
from pathlib import Path
import shutil
import subprocess
import sys

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = Path.home() / "Desktop/cats_affinity_work/out"
PREVIEW = ROOT / "captures/map_new"
BATCHES = [
    ["ground"],
    ["garden", "farm", "temple", "site", "diner"],
    ["manor", "theater", "lodge", "harbor", "agency", "van", "stops"],
]


def main():
    designs = PREVIEW / "designs"
    designs.mkdir(parents=True, exist_ok=True)
    for parts in BATCHES:
        subprocess.run([sys.executable, "tools/affinity/build.py", "level_map", "--preview", "--only", *parts],
                       cwd=ROOT, check=True)
        images = sorted(OUT.glob("map_*.png"))
        if len(images) != len(parts) + int("stops" in parts):
            raise RuntimeError(f"Incomplete map batch {parts}")
        for image in images:
            design = image.with_suffix(".afdesign")
            shutil.copy2(design, designs / design.name)
            shutil.copy2(image, PREVIEW / image.name)
    subprocess.run([sys.executable, str(HERE / "mock_map.py"), str(PREVIEW), str(PREVIEW)], check=True)
    with Image.open(PREVIEW / "map_phone.png") as phone:
        phone.resize((1664, 768), Image.Resampling.LANCZOS).save(PREVIEW / "phone_1664.png")


if __name__ == "__main__":
    main()
