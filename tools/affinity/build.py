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
"""

from __future__ import annotations

import argparse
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


def build(name: str, preview: bool, force: bool) -> bool:
    source = (HERE / f"{name}.js").read_text(encoding="utf8")
    for template in re.findall(r"^// template: (\S+)", source, re.M):
        shutil.copy2(DESIGNS / f"{template}.afdesign", WORK / f"{template}.afdesign")
    out = WORK / "out"
    out.mkdir(exist_ok=True)
    for old in out.iterdir():
        old.unlink()
    script = WORK / f"{name}.run.js"
    kit = (HERE / "kit.js").read_text(encoding="utf8")
    script.write_text(f"const WORK = '{WORK.as_posix()}';\n{kit}\n{source}", encoding="utf8")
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
        for image in images:
            shutil.copy2(image, ROOT / "assets" / image.name)
        for design in out.glob("*.afdesign"):
            if (DESIGNS / design.name).exists() and not force:
                print(f"kept the existing {design.name} (--force replaces it)")
            else:
                shutil.copy2(design, DESIGNS / design.name)
        print(f"{name}: {len(images)} images -> assets/")
    return True


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*")
    parser.add_argument("--preview", action="store_true")
    parser.add_argument("--force", action="store_true", help="replace design files that already exist")
    parser.add_argument("--clean", action="store_true")
    args = parser.parse_args()
    WORK.mkdir(exist_ok=True)
    results = [build(name, args.preview, args.force) for name in args.names]
    if args.clean:
        shutil.rmtree(WORK)
        print(f"removed {WORK}")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
