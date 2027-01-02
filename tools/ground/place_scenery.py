"""Puts scenery on the ground of a level by name, or shows what it has. The editor does the same with the tiles of `TileScenery`.

    python tools/ground/place_scenery.py Map01                                  # lists what stands where
    python tools/ground/place_scenery.py Map01 "pond@8,1" "pansies@3,1"         # replaces all of it
    python tools/ground/place_scenery.py Map01 --map                            # draws the cells as letters

Places are cells of 128 pixels, the same as those of the road and the cats. A phone shows the cells 0 to 12 across and 0 to 5
down, a tablet some rows more. Cats stand on 0 to `max_cell_x` and 0 to `max_cell_y`.
"""

from __future__ import annotations

import argparse
import base64
import json
import re
import struct
from pathlib import Path

ROOT: Path = Path(__file__).resolve().parent.parent.parent
NODE: str = '[node name="TileScenery" parent="."'


def read_road(text: str) -> set[tuple[int, int]]:
    numbers = [int(n) for n in re.search(r'name="TileRoad".*?tile_data = PackedInt32Array\((.*?)\)', text, re.S).group(1).split(",")]
    return {(place & 0xFFFF, place >> 16) for place in numbers[::3]}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("level")
    parser.add_argument("things", nargs="*", metavar="thing@x,y")
    parser.add_argument("--set", help="the tile set, such as garden. Only needed the first time")
    parser.add_argument("--map", action="store_true", help="draw the cells: # road, S solid, f flat")
    args = parser.parse_args()
    path = ROOT / f"scenes/maps/{args.level}.tscn"
    text = path.read_bytes().decode("utf8")
    found = re.search(r'res://assets/ground/(\w+)\.tres" type="TileSet"', text)
    name = args.set or (found and found.group(1))
    if not name:
        parser.error("this level has no scenery yet: name its tile set with --set")
    facts = json.loads((ROOT / "tools/ground/scenery.json").read_text(encoding="utf8"))[name]["things"]
    if args.things:
        data = struct.pack("<H", 0)
        for thing in args.things:
            what, place = thing.split("@")
            data += struct.pack("<hhHHHH", *map(int, place.split(",")), 0, *facts[what]["cell"], 0)
        if not found:
            first = text.index("\n[sub_resource")
            text = text[:first] + f'[ext_resource path="res://assets/ground/{name}.tres" type="TileSet" id="scenery"]\n' + text[first:]
            text = re.sub(r"load_steps=(\d+)", lambda steps: f"load_steps={int(steps[1]) + 1}", text, count=1)
            after = text.index("[node ", text.index('[node name="Road" parent="."') + 5)
            text = text[:after] + f'{NODE} index="4"]\ntile_map_data = PackedByteArray("")\ntile_set = ExtResource("scenery")\n\n' + text[after:]
        text = text.replace(f'res://assets/ground/{found.group(1)}.tres" type="TileSet"', f'res://assets/ground/{name}.tres" type="TileSet"') if found else text
        text = re.sub(r'(name="TileScenery" parent="\.".*?tile_map_data = PackedByteArray\().*?\)', lambda start: f'{start[1]}"{base64.b64encode(data).decode()}")', text, count=1, flags=re.S)
        path.write_bytes(text.encode("utf8"))
    data = base64.b64decode(re.search(r'name="TileScenery" parent="\.".*?tile_map_data = PackedByteArray\("(.*?)"\)', text, re.S).group(1))
    names = {tuple(f["cell"]): what for what, f in facts.items()}
    covered: dict[tuple[int, int], str] = {}
    for at in range(2, len(data), 12):
        x, y, _, column, row, _ = struct.unpack("<hhHHHH", data[at : at + 12])
        what = names[column, row]
        print(f"{what}@{x},{y}", end="  ")
        wide, high = facts[what].get("size", [1, 1])
        for cell in ((x + i, y + j) for i in range(wide) for j in range(high)):
            if cell in covered or cell in read_road(text):
                print(f"(lies over something at {cell[0]},{cell[1]})", end="  ")
            covered[cell] = "S" if facts[what]["solid"] else "f"
    print()
    if args.map:
        road = read_road(text)
        for y in range(10):
            print("".join("#" if (x, y) in road else covered.get((x, y), ".") for x in range(15)))


if __name__ == "__main__":
    main()
