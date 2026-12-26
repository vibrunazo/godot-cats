"""Makes short videos of parts of the level map, to see its water, smoke and other small movements.

    python tools/capture/film_map.py river smoke_cabin             # areas from the list below
    python tools/capture/film_map.py 400,280,460,300 --seconds 8   # x, y, width, height in pixels of the map
    python tools/capture/film_map.py phone --seconds 18 --birds    # with a flock of birds from the start
    python tools/capture/film_map.py 0,0,360,240 --seconds 9 --follow   # stays with the first bird of a flock
"""
import argparse
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from run_godot import run_godot

ROOT = Path(__file__).resolve().parents[2]
AREAS = {
    "all": "0,0,1935,1290",
    "phone": "135,261,1664,768",
    "wheat": "400,630,360,240",
    "flowers": "740,960,460,307",
    "lake": "450,290,420,280",
    "river": "580,570,420,280",
    "river_end": "480,900,420,280",
    "smoke_cheese": "250,490,330,220",
    "smoke_cabin": "830,170,330,220",
}


def film(area: str, seconds: float, out: Path, *extra: str) -> None:
    name = area.replace(",", "_")
    frames = out / f"frames_{name}"
    shutil.rmtree(frames, ignore_errors=True)
    frames.mkdir(parents=True)
    result = run_godot(["--path", str(ROOT), "--fixed-fps", "30", "-s", "res://tools/capture/film_map.gd", "--", f"area={AREAS.get(area, area)}", f"frames={round(seconds * 30)}", f"out={frames.as_posix()}", *extra], timeout=60)
    for line in (result.stdout + result.stderr).splitlines():
        if "ERROR" in line or "error" in line:
            print(line)
    video = out / f"map_{name}.mp4"
    subprocess.run([shutil.which("ffmpeg"), "-y", "-v", "error", "-framerate", "30", "-i", str(frames / "%03d.jpg"), "-pix_fmt", "yuv420p", "-crf", "18", str(video)], check=True)
    print(video, len(list(frames.iterdir())), "frames")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("area", nargs="+", help=f"{', '.join(AREAS)}, or x,y,width,height")
    parser.add_argument("--seconds", type=float, default=5.0)
    parser.add_argument("--birds", action="store_true", help="send a flock right away")
    parser.add_argument("--follow", action="store_true", help="send a flock and stay with its first bird")
    parser.add_argument("--out", type=Path, default=ROOT / "captures/map")
    args = parser.parse_args()
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda area: film(area, args.seconds, args.out, *[name for name in ("birds", "follow") if getattr(args, name)]), args.area))
