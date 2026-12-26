"""Plays an exported copy of the game in the Android emulator, for what a desktop cannot show: touch and the back button.

    emulator -avd <name> -read-only -no-window -no-audio -gpu host        # start this first and leave it running
    python tools/capture/emulator.py tap:582,706 tap:812,632 back back     # build, install, start, then do these steps
    python tools/capture/emulator.py --keep tap:832,706 wait:2 back        # go on with the game as it is

Steps: `tap:x,y`, `swipe:x,y,x2,y2` and `edge` (the back gesture; in full screen the first one only brings back the bars
of Android, so it swipes twice), `back` (the button) and `wait:seconds`. Places are pixels of the 1664x768 screen the
menus are laid out in. After each step it takes a picture, and at the end all of them are on one sheet.
The game only draws in the emulator with the Compatibility renderer, so a copy of the project is exported with that.
"""
from __future__ import annotations

import argparse
import io
import os
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

from PIL import Image

from run_godot import resolve_godot

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = "com.example.cats"
FOLDERS = ("addons", "assets", "locale", "resources", "scenes", "scripts")
STAGE = (1664, 768)
SDK = Path(os.environ.get("ANDROID_HOME", Path(os.environ.get("LOCALAPPDATA", "")) / "Android/Sdk"))
ADB = shutil.which("adb") or str(SDK / "platform-tools/adb.exe")


def adb(*args: object) -> subprocess.CompletedProcess[bytes]:
    return subprocess.run([ADB, *map(str, args)], capture_output=True, timeout=60)


def export(copy: Path) -> Path:
    for file in ROOT.iterdir():
        if file.is_file() and file.suffix != ".md":
            shutil.copy2(file, copy / file.name)
    for folder in FOLDERS:
        shutil.copytree(ROOT / folder, copy / folder)
    shutil.copytree(ROOT / ".godot", copy / ".godot", ignore=shutil.ignore_patterns("editor", "shader_cache", "exported"))
    settings = copy / "project.godot"
    text = settings.read_text(encoding="utf-8")
    line = 'renderer/rendering_method.mobile="gl_compatibility"\n'
    text = text.replace("[rendering]\n", "[rendering]\n\n" + line, 1) if "[rendering]\n" in text else f"{text.rstrip()}\n\n[rendering]\n\n{line}"
    settings.write_text(text, encoding="utf-8")
    apk = copy / "emulator.apk"
    done = subprocess.run([resolve_godot(), "--headless", "--path", str(copy), "--export-debug", "Android", str(apk)],
                          capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=90)
    if not apk.exists():
        raise SystemExit("export failed:\n" + "\n".join(l for l in (done.stdout + done.stderr).splitlines() if "ERROR" in l))
    return apk


def install() -> None:
    # Windows may hold a file of the copy a little longer, which is no reason to fail.
    with tempfile.TemporaryDirectory(prefix="cats_emulator_", ignore_cleanup_errors=True) as folder:
        apk = export(Path(folder))
        adb("wait-for-device")
        adb("uninstall", PACKAGE)  # the emulator runs out of space with two copies
        done = adb("install", "--no-incremental", apk)
    if b"Success" not in done.stdout:
        raise SystemExit((done.stdout + done.stderr).decode(errors="replace")[-400:])
    adb("shell", "monkey", "-p", PACKAGE, "-c", "android.intent.category.LAUNCHER", 1)
    time.sleep(11)


def picture() -> Image.Image:
    return Image.open(io.BytesIO(adb("exec-out", "screencap", "-p").stdout)).convert("RGB")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("steps", nargs="*")
    parser.add_argument("--keep", action="store_true", help="use the game that is already running")
    parser.add_argument("--out", type=Path, default=ROOT / "captures/emulator.jpg")
    args = parser.parse_args()
    if not args.keep:
        install()
    shots = [("start", picture())]
    wide, high = shots[0][1].size
    scale = min(wide / STAGE[0], high / STAGE[1])
    left, top = (wide - STAGE[0] * scale) / 2, (high - STAGE[1] * scale) / 2
    for step in args.steps:
        action, _, values = step.partition(":")
        numbers = [float(v) for v in values.split(",") if v]
        points = [round(v * scale + (top if i % 2 else left)) for i, v in enumerate(numbers)]
        if action == "tap":
            adb("shell", "input", "tap", *points)
        elif action == "swipe":
            adb("shell", "input", "swipe", *points, 350)
        elif action == "edge":
            for _ in range(2):
                adb("shell", "input", "swipe", 2, high // 2, wide // 3, high // 2, 180)
                time.sleep(0.8)
        elif action == "back":
            adb("shell", "input", "keyevent", 4)
        elif action == "wait":
            time.sleep(numbers[0])
        else:
            raise SystemExit(f"unknown step {step}")
        time.sleep(1.3)
        shots.append((step, picture()))
        print(step, "running" if adb("shell", "pidof", PACKAGE).stdout.strip() else "CLOSED", flush=True)
    cell = (600, round(600 * high / wide))
    sheet = Image.new("RGB", (cell[0] * 3 + 8, (cell[1] + 4) * ((len(shots) + 2) // 3)))
    for i, (_, shot) in enumerate(shots):
        sheet.paste(shot.resize(cell), (i % 3 * (cell[0] + 4), i // 3 * (cell[1] + 4)))
    args.out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(args.out, quality=88)
    print(args.out)


if __name__ == "__main__":
    main()
