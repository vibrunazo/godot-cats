"""Makes a short video of the title, in which every fighter threatens the enemy once.

    python tools/capture/film_title.py                      # as on a phone
    python tools/capture/film_title.py phone wide tablet    # also a wider phone and a tablet
    python tools/capture/film_title.py --song 0 68          # with sound: the lightning and the song from 0 and from 68 s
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


def film_song(start: float, seconds: float, out: Path) -> Path:
    """Films the title from a moment of its song on, with sound, as the player sees it."""
    out.mkdir(parents=True, exist_ok=True)
    raw = out / f"song_{start:g}.avi"
    given = [f"size={SHAPES['phone']}", f"song={start}"]
    # Godot records the frames and the sound of the same moments, however long a frame takes.
    result = run_godot(["--path", str(ROOT), "--write-movie", str(raw), "--fixed-fps", "60", "--quit-after", str(round(seconds * 60)),
                        "-s", "res://tools/capture/film_title.gd", "--", *given], timeout=110)
    for line in (result.stdout + result.stderr).splitlines():
        if "ERROR" in line and "still in use" not in line:
            print(line)
    video = out / f"title_song_{start:g}.mp4"
    subprocess.run([shutil.which("ffmpeg"), "-y", "-v", "error", "-i", str(raw), "-pix_fmt", "yuv420p", "-vf", "scale=1248:-2", "-crf", "21",
                    "-c:a", "aac", "-b:a", "160k", "-movflags", "+faststart", str(video)], check=True)
    raw.unlink()
    print(video, f"{video.stat().st_size / 1e6:.1f} MB")
    return video


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("shape", nargs="*", default=["phone"], help=", ".join(SHAPES))
    parser.add_argument("--seconds", type=float, default=9.0)
    parser.add_argument("--song", type=float, nargs="+", metavar="START", help="film with sound from these seconds of the song on")
    parser.add_argument("--out", type=Path, default=ROOT / "captures/title")
    args = parser.parse_args()
    with ThreadPoolExecutor(3) as pool:
        if args.song:
            list(pool.map(lambda start: film_song(start, args.seconds, args.out), args.song))
            raise SystemExit
        list(pool.map(lambda shape: film(shape, args.seconds, args.out), args.shape))
