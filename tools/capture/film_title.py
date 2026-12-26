"""Makes a short video of the title, in which every fighter threatens the enemy once.

    python tools/capture/film_title.py                      # as on a phone
    python tools/capture/film_title.py phone wide tablet    # also a wider phone and a tablet
"""
import argparse
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from run_godot import run_godot

ROOT = Path(__file__).resolve().parents[2]
SHAPES = {"phone": "1248x576", "wide": "1408x576", "tablet": "1024x768"}


def film(shape: str, seconds: float, out: Path) -> Path:
    frames = out / f"frames_{shape}"
    shutil.rmtree(frames, ignore_errors=True)
    frames.mkdir(parents=True)
    given = [f"size={SHAPES[shape]}", f"frames={round(seconds * 30)}", f"out={frames.as_posix()}"]
    result = run_godot(["--path", str(ROOT), "--fixed-fps", "30", "-s", "res://tools/capture/film_title.gd", "--", *given], timeout=60)
    for line in (result.stdout + result.stderr).splitlines():
        if "ERROR" in line:
            print(line)
    video = out / f"title_{shape}.mp4"
    subprocess.run([shutil.which("ffmpeg"), "-y", "-v", "error", "-framerate", "30", "-i", str(frames / "%03d.jpg"), "-pix_fmt", "yuv420p", "-crf", "18", str(video)], check=True)
    print(video, len(list(frames.iterdir())), "frames")
    return video


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("shape", nargs="*", default=["phone"], help=", ".join(SHAPES))
    parser.add_argument("--seconds", type=float, default=7.0)
    parser.add_argument("--out", type=Path, default=ROOT / "captures/title")
    args = parser.parse_args()
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda shape: film(shape, args.seconds, args.out), args.shape))
