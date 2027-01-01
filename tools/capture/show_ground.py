"""Shows a level with other pictures as its ground, each with the same cats and mice on it.

    python tools/capture/show_ground.py Map01 captures/ground none captures/ground/a.png

writes `show_none.png` (the level as it is) and `show_a.png` into `captures/ground`. `tools/ground/build.py` makes such pictures.
"""

from __future__ import annotations

import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from run_godot import run_godot

ROOT: Path = Path(__file__).resolve().parent.parent.parent
CATS: str = "Cat1@2,2;Cat2@4,2;Cat3@5,4;Cat5@6,2;Cat6@3,4;Cat7@7,4;Cat8@8,1;Cat9@9,3;Cat10@4,1"
MICE: str = "regular@150;regular@330;kangaroo@420;regular@510@3;burrow@600;mother@700;prankster@800;regular@900;king@1020;regular@1140"


def show(level: str, folder: Path, ground: str) -> str:
    picture = ground if ground == "none" else (ROOT / ground).resolve().as_posix()
    out = folder / f"show_{Path(ground).stem}.png"
    args = ["--path", ".", "--audio-driver", "Dummy", "-s", "res://tools/capture/show_ground.gd", "--", f"level={level}", f"ground={picture}",
            "size=2496x1152", f"output={out.as_posix()}", f"cats={CATS}", f"mice={MICE}"]
    done = run_godot(args, timeout=60)
    lines = [line for line in ((done.stdout or "") + (done.stderr or "")).splitlines() if "SHOWN" in line or "ERROR" in line]
    return "\n".join(lines[:6]) or f"no picture for {ground}"


if __name__ == "__main__":
    target = (ROOT / sys.argv[2]).resolve()
    target.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(2) as pool:
        print("\n".join(pool.map(lambda ground: show(sys.argv[1], target, ground), sys.argv[3:])))
