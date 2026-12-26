"""Makes a short video of the report after a battle.

    python tools/capture/film_report.py 1:3 5:0:kangaroo           # level 1 won with 3 stars, level 5 lost to kangaroo mice
    python tools/capture/film_report.py 2:2 --lang pt_BR --seconds 6
"""
import argparse
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from run_godot import run_godot

ROOT = Path(__file__).resolve().parents[2]


def film(battle: str, seconds: float, lang: str, out: Path) -> Path:
    level, stars, thief = (battle.split(":") + ["regular"])[:3]
    name = f"{level}_{stars}_{lang}"
    frames = out / f"frames_{name}"
    shutil.rmtree(frames, ignore_errors=True)
    frames.mkdir(parents=True)
    given = [f"level={level}", f"stars={stars}", f"thief={thief}", f"lang={lang}", f"frames={round(seconds * 30)}", f"out={frames.as_posix()}"]
    result = run_godot(["--path", str(ROOT), "--fixed-fps", "30", "-s", "res://tools/capture/film_report.gd", "--", *given], timeout=60)
    for line in (result.stdout + result.stderr).splitlines():
        if "ERROR" in line:
            print(line)
    video = out / f"report_{name}.mp4"
    subprocess.run([shutil.which("ffmpeg"), "-y", "-v", "error", "-framerate", "30", "-i", str(frames / "%03d.jpg"), "-pix_fmt", "yuv420p", "-crf", "18", str(video)], check=True)
    print(video, len(list(frames.iterdir())), "frames")
    return video


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("battle", nargs="+", help="level:stars, or level:0:kind of mouse for a lost one")
    parser.add_argument("--seconds", type=float, default=7.0)
    parser.add_argument("--lang", default="en")
    parser.add_argument("--out", type=Path, default=ROOT / "captures/report")
    args = parser.parse_args()
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda battle: film(battle, args.seconds, args.lang, args.out), args.battle))
