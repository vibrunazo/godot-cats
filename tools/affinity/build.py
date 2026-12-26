"""Build sprites in Affinity from the scripts in this folder.

    python tools/affinity/build.py cat08_diva            # draw, then copy the PNGs into assets/
    python tools/affinity/build.py cat08_diva --preview  # draw only, leave the results in the working folder
    python tools/affinity/build.py --clean               # remove the working folder

Affinity needs to be running with its MCP server on (port 6767). Its scripts can only read and write on the
Desktop, so templates are copied to a working folder there and the results are copied back:
`out/*.png` goes to assets/, `out/*.afdesign` to the design folder (an existing design is kept, since it may
hold hand edits, unless --force is given). A script names its template in a
first line such as `// template: cat01`. A line such as `// crop: mouse04_body = mouse04 36 34 89 60` cuts an
image (x, y, width, height) out of an exported one, for sheets and for sprites smaller than their document.
A line such as `// uses: panel` puts panel.js in front of the script. A line such as `// folder: report` puts the images into that folder of assets/.
A line such as `// text: Merienda-Regular HIRED CLAWS` offers each word as path text in `TEXT.HIRED`, 100 units tall
and centered on 0, 0. `--only witch king` fills the list `ONLY`, for scripts that can draw a part of their images.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
DESIGNS = Path(os.environ.get("CATS_DESIGN_DIR", "G:/My Drive/dev/svg/cats"))
WORK = Path.home() / "Desktop" / "cats_affinity_work"


def text_paths(source: str) -> dict[str, str]:
    """Outlines of the words a script asks for, as path text."""
    from fontTools.pens.recordingPen import DecomposingRecordingPen
    from fontTools.ttLib import TTFont

    words: dict[str, str] = {}
    for font_name, line in re.findall(r"^// text: (\S+) (.+)", source, re.M):
        font = TTFont(ROOT / "assets" / "fonts" / f"{font_name}.ttf")
        glyphs, cmap = font.getGlyphSet(), font.getBestCmap()
        scale = 100 / font["OS/2"].sCapHeight
        for word in line.split():
            advance = sum(glyphs[cmap[ord(c)]].width for c in word)
            x, out = -advance / 2, []
            for c in word:
                pen = DecomposingRecordingPen(glyphs)
                glyphs[cmap[ord(c)]].draw(pen)
                at = lambda p, x=x: ((p[0] + x) * scale, 50 - p[1] * scale)
                last = (0.0, 0.0)
                for op, points in pen.value:
                    p = [at(q) for q in points if q is not None]
                    if op == "moveTo":
                        out.append("M%.2f %.2f" % p[0])
                    elif op == "lineTo":
                        out.append("L%.2f %.2f" % p[0])
                    elif op == "curveTo":
                        out.append("C" + " ".join("%.2f %.2f" % q for q in p))
                    elif op == "qCurveTo":
                        # A run of quadratic curves with the points between the controls left out.
                        for i, control in enumerate(p[:-1]):
                            end = p[-1] if i == len(p) - 2 else ((control[0] + p[i + 1][0]) / 2, (control[1] + p[i + 1][1]) / 2)
                            a = [last[n] + 2 / 3 * (control[n] - last[n]) for n in (0, 1)]
                            b = [end[n] + 2 / 3 * (control[n] - end[n]) for n in (0, 1)]
                            out.append("C%.2f %.2f %.2f %.2f %.2f %.2f" % (*a, *b, *end))
                            last = end
                    elif op == "closePath":
                        out.append("Z")
                    if p:
                        last = p[-1]
                x += glyphs[cmap[ord(c)]].width
            words[word] = " ".join(out)
    return words


def build(name: str, preview: bool, force: bool, only: list[str]) -> bool:
    source = (HERE / f"{name}.js").read_text(encoding="utf8")
    if name == "level_map":
        # Keep compact grayscale tiles in git. Affinity bitmap fills blend in the canvas RGB space.
        tiles = WORK / "map_tiles"
        tiles.mkdir(exist_ok=True)
        for tile in (ROOT / "tools/map_art/textures").glob("*.png"):
            with Image.open(tile) as image:
                image.convert("RGB").save(tiles / tile.name)
    for template in re.findall(r"^// template: (\S+)", source, re.M):
        shutil.copy2(DESIGNS / f"{template}.afdesign", WORK / f"{template}.afdesign")
    out = WORK / "out"
    out.mkdir(exist_ok=True)
    for old in out.iterdir():
        old.unlink()
    script = WORK / f"{name}.run.js"
    shared = ["kit", *re.findall(r"^// uses: (\S+)", source, re.M)]
    kit = "\n".join((HERE / f"{part}.js").read_text(encoding="utf8") for part in shared)
    values = f"const WORK = '{WORK.as_posix()}', ONLY = {json.dumps(only)};\n"
    if "// text: " in source:
        values += f"const TEXT = {json.dumps(text_paths(source))};\n"
    script.write_text(f"{values}{kit}\n{source}", encoding="utf8")
    try:
        done = subprocess.run(
            ["node", str(ROOT / "tools" / "affinity_mcp_call.mjs"), "call", "execute_script", "--script-file", str(script)],
            capture_output=True, text=True, encoding="utf8", timeout=90, cwd=ROOT,
        )
    except subprocess.TimeoutExpired:
        print(f"{name}: Affinity did not answer within 90 s")
        return False
    print((done.stdout + done.stderr).strip()[-1800:])
    sheets = set()
    for image, sheet, *box in re.findall(r"^// crop: (\S+) = (\S+) (\d+) (\d+) (\d+) (\d+)", source, re.M):
        if (out / f"{sheet}.png").exists():
            x, y, width, height = map(int, box)
            Image.open(out / f"{sheet}.png").convert("RGBA").crop((x, y, x + width, y + height)).save(out / f"{image}.png")
            sheets.add(sheet)
    for sheet in sheets:
        (out / f"{sheet}.png").unlink()
    images = sorted(out.glob("*.png"))
    if done.returncode != 0 or not images:
        print(f"{name}: FAILED")
        return False
    if not preview:
        folder = re.search(r"^// folder: (\S+)", source, re.M)
        target = ROOT / "assets" / (folder.group(1) if folder else "")
        target.mkdir(exist_ok=True)
        for image in images:
            shutil.copy2(image, target / image.name)
        for design in out.glob("*.afdesign"):
            if (DESIGNS / design.name).exists() and not force:
                print(f"kept the existing {design.name} (--force replaces it)")
            else:
                shutil.copy2(design, DESIGNS / design.name)
        print(f"{name}: {len(images)} images -> {target.relative_to(ROOT).as_posix()}/")
    return True


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*")
    parser.add_argument("--preview", action="store_true")
    parser.add_argument("--force", action="store_true", help="replace design files that already exist")
    parser.add_argument("--only", nargs="+", default=[], help="draw only these images, if the script supports it")
    parser.add_argument("--clean", action="store_true")
    args = parser.parse_args()
    WORK.mkdir(exist_ok=True)
    results = [build(name, args.preview, args.force, args.only) for name in args.names]
    if args.clean:
        shutil.rmtree(WORK)
        print(f"removed {WORK}")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
