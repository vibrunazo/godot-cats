"""Prints every level's cats and waves as compact tables, with total health, scales and coins.

Handy for comparing levels at a glance while balancing. Health is the average a wave rolls. Examples:
    python tools/level_table.py
    python tools/level_table.py Map04 Map05
    python tools/level_table.py --totals
"""
import argparse
import json
import math
import re
import sys
from pathlib import Path

MAPS = Path(__file__).resolve().parent.parent / "scenes" / "maps"
YOUNG = {"mother": 5, "king": 24}
YOUNG_HEALTH = 8.0


def worth(health: float) -> float:
    """Mirrors `Mouse.calculate_worth`: the coins a mouse pays and the life it takes."""
    return 0.2 if health <= YOUNG_HEALTH else 1.0 + math.floor(health ** 0.6 / 9.0)


def mean_health(low: float, high: float) -> float:
    """Average of the skewed roll in `Map.spawn_new_mouse`, which favors the small end of the range."""
    low, high = min(low, high), max(low, high)
    fourth = low ** 4 if high == low else (high ** 5 - low ** 5) / (5 * (high - low))
    return low + fourth / (low + high) ** 3


def read_level(path: Path) -> dict:
    text = path.read_text(encoding="utf8")
    start = text.index("wave_list = [") + len("wave_list = ")
    depth, end = 0, start
    for end in range(start, len(text)):
        depth += {"[": 1, "]": -1}.get(text[end], 0)
        if depth == 0:
            break
    waves = json.loads(text[start:end + 1])

    def number(name: str) -> float:
        for source in (text, (MAPS / "Map.tscn").read_text(encoding="utf8")):
            found = re.search(rf"^{name} = ([\d.]+)", source, re.M)
            if found:
                return float(found.group(1))
        return 20.0

    cats = re.search(r"^available_cats = .*?\[(.*?)\]\)", text, re.M)
    follow = re.search(r'^next_map = "(\w+)"', text, re.M)
    return {
        "waves": waves, "coins": number("coins"), "life": number("life"),
        "cats": re.findall(r'"(\w+)"', cats.group(1)) if cats else ["(default)"],
        "next": follow.group(1) if follow else "Map02",
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("levels", nargs="*")
    parser.add_argument("--totals", action="store_true", help="one line per level, without its waves")
    args = parser.parse_args()
    for path in sorted(MAPS.glob("Map[0-9][0-9].tscn")):
        if args.levels and path.stem not in args.levels:
            continue
        level = read_level(path)
        health = scales = count = coins = 0.0
        lines = []
        kinds = {}
        for wave in level["waves"]:
            kind = wave.get("type", "regular")
            if kind == "regular" and wave["size_max"] <= YOUNG_HEALTH:
                kind = "tiny"
            young = wave.get("young", YOUNG.get(wave.get("type"), 0))
            total = wave["spawns"] * (mean_health(wave["size_min"], wave["size_max"]) + young * YOUNG_HEALTH)
            pay = wave["spawns"] * (worth(wave["size_max"]) + young * worth(YOUNG_HEALTH))
            coins += pay
            health += total
            scales += wave["spawns"] * wave.get("armor", 0)
            count += wave["spawns"] * (1 + young)
            kinds[kind] = kinds.get(kind, 0) + wave["spawns"]
            lines.append(f"  {wave['start']:>4}s {kind:<9} x{wave['spawns']:<3} every {wave['cooldown']:<4} "
                         f"{wave['size_min']:>4}-{wave['size_max']:<4} hp  armor {wave.get('armor', 0):<2} = {total:.0f} hp, ${pay:.0f}")
        last = max(w["start"] + w["spawns"] * w["cooldown"] for w in level["waves"])
        print(f"{path.stem}: ${level['coins']:.0f}, {level['life']:.0f} life, {len(level['cats'])} cats "
              f"({' '.join(level['cats'])}), then {level['next']}")
        print(f"  {health:.0f} hp, {scales:.0f} scales, ${coins:.0f} to earn, {count:.0f} mice, last spawn at {last:.0f}s, "
              + ", ".join(f"{n} {k}" for k, n in kinds.items()))
        if not args.totals:
            print("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main())
