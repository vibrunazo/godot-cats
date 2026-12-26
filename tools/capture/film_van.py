"""Makes a short video of the van driving on the level map, seen close up.

    python tools/capture/film_van.py 2 5 --out captures/van      # the drives after two and after five levels won
    python tools/capture/film_van.py 6-5 1-4                     # the drives after a tap on level 5 and on level 4
"""
import argparse
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from run_godot import run_godot

ROOT = Path(__file__).resolve().parents[2]


def film(drive: str, out: Path) -> Path:
    frames = out / f"frames_{drive}"
    start, tapped, goal = drive.partition("-")
    order = [f"from={start}", f"to={goal}"] if tapped else [f"won={drive}"]
    shutil.rmtree(frames, ignore_errors=True)
    frames.mkdir(parents=True)
    result = run_godot(["--path", str(ROOT), "--fixed-fps", "30", "-s", "res://tools/capture/film_van.gd", "--", *order, f"out={frames.as_posix()}"], timeout=60)
    for line in (result.stdout + result.stderr).splitlines():
        if "ERROR" in line:
            print(line)
    video = out / f"van_{drive}.mp4"
    subprocess.run([shutil.which("ffmpeg"), "-y", "-v", "error", "-framerate", "30", "-i", str(frames / "%03d.jpg"), "-pix_fmt", "yuv420p", "-crf", "18", str(video)], check=True)
    print(video, len(list(frames.iterdir())), "frames")
    return video


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("drive", nargs="+", help="levels won, or from-to")
    parser.add_argument("--out", type=Path, default=ROOT / "captures/van")
    args = parser.parse_args()
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda drive: film(drive, args.out), args.drive))
