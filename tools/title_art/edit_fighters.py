"""Changes the fighters of the title painting without touching anything else in it.

Run in tools/title_art:
    python edit_fighters.py crop               close-ups of both teams, edit/cats_before.jpg and edit/mice_before.jpg
    cd edit && python ../../map_art/paint/run.py cats_light 1:1 cats_before.jpg ../ref_cats.png      (prompt: cats_light.txt)
    python ../../map_art/paint/run.py cats_lean 1:1 cats_light.jpg     (a second change starts from the picture of the first)
    python edit_fighters.py merge lean         puts edit/cats_lean.jpg and edit/mice_lean.jpg into storm_final.jpg

Cutting out and putting back both start from takes/storm_armored.jpg. A close-up comes back at 1024x1024, which is about as sharp as the painting, while
an edit of the whole painting would leave every fighter with a third of that. Afterwards find_fighters.py and
build_layers.py need to run again; points of find_fighters.py that lay on something removed need another place.
"""

from __future__ import annotations

import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

HERE: Path = Path(__file__).resolve().parent
PATCH: Path = HERE.parent / "map_art/paint/patch.py"
START: Path = HERE / "takes/storm_armored.jpg"
WIDTH: int = 2688  # the positions below are pixels of a painting this wide
CLOSE_UPS: dict[str, tuple[int, int, int, int]] = {"cats": (240, 380, 1400, 1540), "mice": (1340, 340, 2500, 1500)}
# Around each team, parted where the fists nearly touch.
AREAS: dict[str, list[tuple[int, int]]] = {
    "cats": [(262, 1000), (300, 740), (420, 640), (520, 600), (620, 480), (960, 480), (1010, 600), (1240, 640), (1376, 900),
             (1376, 1180), (1290, 1400), (640, 1440), (300, 1440), (262, 1280)],
    "mice": [(1377, 960), (1440, 800), (1640, 800), (1640, 520), (1740, 470), (2050, 440), (2380, 440), (2490, 700),
             (2490, 1180), (2420, 1440), (1700, 1440), (1377, 1360)],
}


def main() -> None:
    painting = Image.open(START).convert("RGB")
    scale: float = painting.width / WIDTH
    boxes = {team: [round(v * scale) for v in box] for team, box in CLOSE_UPS.items()}
    if sys.argv[1] == "crop":
        for team, box in boxes.items():
            painting.crop(box).save(HERE / f"edit/{team}_before.jpg", quality=95)
        return
    with tempfile.TemporaryDirectory() as folder:
        done: Path = START
        for team, box in boxes.items():
            corners = [f"{round(x * scale)},{round(y * scale)}" for x, y in AREAS[team]]
            result: Path = Path(folder) / f"{team}.png"
            subprocess.run([sys.executable, str(PATCH), str(done), str(HERE / f"edit/{team}_{sys.argv[2]}.jpg"), str(result),
                            *corners, "--at", ",".join(map(str, box))], check=True)
            done = result
        Image.open(done).save(HERE / "storm_final.jpg", quality=95)


if __name__ == "__main__":
    main()
