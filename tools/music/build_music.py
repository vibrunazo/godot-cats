"""Turns the takes in `takes/` into the songs in `assets/audio/music/`, so that they loop without a seam.

    python tools/music/build_music.py              builds every song
    python tools/music/build_music.py title        builds one
    python tools/music/build_music.py --seams      also leaves ten seconds around each loop in captures/music/ to listen to

A song plays once from its start to `leave` and then goes on at `enter`, so its opening is heard only once. Both are places
in the take, in seconds, with the same music before them. A loud hit right after them hides the change. The last moments
before `leave` fade over into the ones before `enter`, and the game goes on at `enter` (`loop_offset` in the .import file).
A `patch` is a file with a part of the take that was changed, and the second it belongs at.

Needs numpy and ffmpeg.
"""
import argparse
import pathlib
import re
import subprocess

import numpy as np

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SONGS = ROOT / "assets/audio/music"
RATE = 44100

RECIPES: dict[str, dict] = {
    # 140 beats per minute, so two bars take 3.429 s. The last hit is at 82.329 and rings over the guitar of the opening,
    # which leads to the second hit of the opening at 3.472. Both places are 20 ms before the hit.
    # The patch has a lead guitar in the place of high strings, which the user found shrill.
    "title": {"take": "title_metal.flac", "patch": ("title_guitar.flac", 41.166), "enter": 3.452, "leave": 82.329 + 2 * 4 * 60 / 140 - 0.02, "blend": 0.25, "lufs": -17.0},
    # The places of the others come from find_loops.py. The song of the map is calmer than the battles, and softer as well.
    "map": {"take": "map.ogg", "enter": 10.778, "leave": 100.778, "blend": 0.15, "lufs": -19.0},
    "farm": {"take": "farm.ogg", "enter": 10.992, "leave": 93.492, "blend": 0.15, "lufs": -17.0},
    "temple": {"take": "temple.ogg", "enter": 12.630, "leave": 89.152, "blend": 0.15, "lufs": -17.0},
    "site": {"take": "site.ogg", "enter": 20.844, "leave": 104.232, "blend": 0.15, "lufs": -17.0},
    "desert": {"take": "desert.ogg", "enter": 34.814, "leave": 111.613, "blend": 0.15, "lufs": -17.0},
    "manor": {"take": "manor.ogg", "enter": 21.213, "leave": 109.634, "blend": 0.15, "lufs": -17.0},
    "theater": {"take": "theater.ogg", "enter": 35.307, "leave": 110.791, "blend": 0.15, "lufs": -17.0},
    "ski": {"take": "ski.ogg", "enter": 6.538, "leave": 103.929, "blend": 0.15, "lufs": -17.0},
    "harbor": {"take": "harbor.ogg", "enter": 44.474, "leave": 109.779, "blend": 0.15, "lufs": -17.0},
    "street": {"take": "street.ogg", "enter": 9.224, "leave": 98.824, "blend": 0.15, "lufs": -17.0},
}


def read(path: pathlib.Path) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).astype(np.float64)


def write(path: pathlib.Path, sound: np.ndarray) -> None:
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-i", "-",
                    "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "5", str(path)],
                   input=sound.astype(np.float32).tobytes(), check=True)


def loudness(sound: np.ndarray) -> float:
    report = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-i", "-",
                             "-af", "ebur128", "-f", "null", "-"], input=sound.astype(np.float32).tobytes(), check=True, capture_output=True)
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", report.stderr.decode())[-1])


def build(name: str, seams: bool) -> None:
    recipe = RECIPES[name]
    take = read(HERE / "takes" / recipe["take"])
    if "patch" in recipe:
        file, second = recipe["patch"]
        patch = read(HERE / "takes" / file)
        start = round(second * RATE)
        take[start:start + len(patch)] = patch
    enter, leave, blend = (round(recipe[key] * RATE) for key in ("enter", "leave", "blend"))
    song = take[:leave].copy()
    share = np.linspace(0.0, 1.0, blend)[:, None]
    song[-blend:] = song[-blend:] * np.cos(share * np.pi / 2) + take[enter - blend:enter] * np.sin(share * np.pi / 2)
    song *= 10 ** ((recipe["lufs"] - loudness(song)) / 20)
    target = SONGS / f"{name}.ogg"
    write(target, song)
    print(f"{target.relative_to(ROOT)}: {len(song) / RATE:.3f} s, goes on at {enter / RATE:.3f} s, "
          f"{loudness(song):.1f} LUFS, peak {20 * np.log10(np.abs(song).max()):.1f} dB, {target.stat().st_size / 1e6:.2f} MB")
    settings = target.with_suffix(".ogg.import")
    if settings.exists():
        text = settings.read_text(encoding="utf-8")
        text = re.sub(r"(?m)^loop=.*$", "loop=true", text)
        text = re.sub(r"(?m)^loop_offset=.*$", f"loop_offset={enter / RATE:.6f}", text)
        settings.write_text(text, encoding="utf-8", newline="\n")
    else:
        print("  Import the project once and run this again, so the loop gets into the .import file.")
    if seams:
        folder = ROOT / "captures/music"
        folder.mkdir(parents=True, exist_ok=True)
        write(folder / f"{name}_seam.ogg", np.concatenate([song[-7 * RATE:], song[enter:enter + 7 * RATE]]))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("songs", nargs="*", metavar="song", help="which songs, all without any")
    parser.add_argument("--seams", action="store_true", help="leave the sound around each loop in captures/music/")
    options = parser.parse_args()
    for wanted in options.songs or RECIPES:
        build(wanted, options.seams)
