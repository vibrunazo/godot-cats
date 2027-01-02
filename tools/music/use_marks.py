"""Puts the lightning that the user marked in the title song into the title screen.

    python tools/music/use_marks.py

`marks/title.txt` is the list as the marking page copies it (`gen audio mark`, see AGENTS.md). Its lines "Big lightning" and
"Small lightning" become `song_hits` of the painting in `scenes/maps/MainScene.tscn`. Other lines, such as parts of the song
that sound wrong, are left out.
"""
import pathlib
import re

HERE = pathlib.Path(__file__).resolve().parent
SCENE = HERE.parents[1] / "scenes/maps/MainScene.tscn"
# As strong as on the pictures of the marking page. From 0.8 on a bolt strikes in the middle.
POWER = {"Big lightning": 1.0, "Small lightning": 0.7}


def main() -> None:
    hits = []
    for line in (HERE / "marks/title.txt").read_text(encoding="utf-8").splitlines():
        found = re.match(r"([\d.]+) (Big lightning|Small lightning)", line)
        if found:
            hits.append((float(found[1]), POWER[found[2]]))
    values = ", ".join(f"{at:g}, {power:g}" for at, power in sorted(hits))
    text = SCENE.read_text(encoding="utf-8")
    text, changed = re.subn(r"(?m)^song_hits = PackedVector2Array\(.*\)$", f"song_hits = PackedVector2Array({values})", text)
    if changed != 1:
        raise SystemExit(f"{SCENE.name} has {changed} lists of song_hits instead of one")
    SCENE.write_text(text, encoding="utf-8", newline="\n")
    print(f"{len(hits)} hits, {sum(power >= 0.8 for _, power in hits)} of them big")


if __name__ == "__main__":
    main()
