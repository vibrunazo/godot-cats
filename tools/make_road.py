"""Turn a list of road corners into the data a Map scene needs.

Run from the repository root, giving cells as x,y (the grid shown is 11 wide and 6 tall):
    python tools/make_road.py "0,1 3,1 3,4 6,4"
Prints a sketch of the road, its length, the `TileRoad` tile data, the `Curve2D` points and
the `Cheese` position. Corners are rounded the same way as in the existing levels.
"""

from __future__ import annotations

import math
import sys

CELL: int = 128
CORNER_CUT: int = 32
# The Path2D node in Map.tscn sits at (128, 64), so curve points are relative to that.
PATH_ORIGIN: tuple[int, int] = (128, 64)

Cell = tuple[int, int]

# Which sides of the cell the road leaves through -> atlas tile, as used by the existing levels.
TILES: dict[frozenset[str], tuple[int, int]] = {
    frozenset("EW"): (0, 2),
    frozenset("NS"): (0, 3),
    frozenset("ES"): (1, 2),
    frozenset("SW"): (2, 2),
    frozenset("EN"): (1, 3),
    frozenset("NW"): (2, 3),
    frozenset("NESW"): (0, 5),
}
SKETCH: dict[frozenset[str], str] = {
    frozenset("EW"): "-",
    frozenset("NS"): "|",
    frozenset("ES"): "r",
    frozenset("SW"): "7",
    frozenset("EN"): "L",
    frozenset("NW"): "J",
    frozenset("NESW"): "+",
}
# Dead ends, by the one side the road leaves through.
STUBS: dict[str, tuple[int, int]] = {"E": (0, 4), "W": (1, 4), "S": (2, 4), "N": (2, 5)}


def side(a: Cell, b: Cell) -> str:
    """Return the side of cell `a` that faces the neighbouring cell `b`."""
    return {(1, 0): "E", (-1, 0): "W", (0, 1): "S", (0, -1): "N"}[(b[0] - a[0], b[1] - a[1])]


def walk(corners: list[Cell]) -> list[Cell]:
    """Expand corners into every cell the road passes through, in order."""
    cells: list[Cell] = [corners[0]]
    for a, b in zip(corners, corners[1:]):
        if (a[0] != b[0]) == (a[1] != b[1]):
            raise SystemExit(f"{a} to {b} is not a straight horizontal or vertical run")
        step: Cell = ((b[0] > a[0]) - (b[0] < a[0]), (b[1] > a[1]) - (b[1] < a[1]))
        while cells[-1] != b:
            cells.append((cells[-1][0] + step[0], cells[-1][1] + step[1]))
    return cells


def center(cell: Cell) -> tuple[int, int]:
    """Return a cell's center relative to the Path2D node."""
    return (cell[0] * CELL + CELL // 2 - PATH_ORIGIN[0], cell[1] * CELL + CELL // 2 - PATH_ORIGIN[1])


def curve_points(corners: list[Cell]) -> list[tuple[int, int]]:
    """Return curve points with each corner cut diagonally."""
    points: list[tuple[int, int]] = [center(corners[0])]
    for prev, here, following in zip(corners, corners[1:], corners[2:]):
        c: tuple[int, int] = center(here)
        for other in (prev, following):
            direction: Cell = ((other[0] > here[0]) - (other[0] < here[0]), (other[1] > here[1]) - (other[1] < here[1]))
            points.append((c[0] + direction[0] * CORNER_CUT, c[1] + direction[1] * CORNER_CUT))
    points.append(center(corners[-1]))
    return points


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 1
    corners: list[Cell] = [(int(x), int(y)) for x, y in (c.split(",") for c in sys.argv[1].split())]
    cells: list[Cell] = walk(corners)
    sides: dict[Cell, set[str]] = {cell: set() for cell in cells}
    for a, b in zip(cells, cells[1:]):
        sides[a].add(side(a, b))
        sides[b].add(side(b, a))

    data: list[str] = []
    sketch: dict[Cell, str] = {}
    for cell, open_sides in sides.items():
        if cell == cells[0]:
            tile, mark = STUBS[min(open_sides)], "S"
        elif cell == cells[-1]:
            tile, mark = STUBS[min(open_sides)], "E"
        else:
            tile, mark = TILES[frozenset(open_sides)], SKETCH[frozenset(open_sides)]
        sketch[cell] = mark
        data += [str(cell[0] | cell[1] << 16), str(tile[0] << 16), str(tile[1])]

    for y in range(max(5, max(c[1] for c in cells)) + 1):
        print("".join(sketch.get((x, y), ".") for x in range(11)))
    points: list[tuple[int, int]] = curve_points(corners)
    print(f"road length: {sum(math.dist(a, b) for a, b in zip(points, points[1:])):.0f} px")
    print("tile_data:", ", ".join(data))
    print("curve points:", ", ".join(f"0, 0, 0, 0, {x}, {y}" for x, y in points), f"(point_count = {len(points)})")
    end: tuple[int, int] = center(cells[-1])
    print(f"end of road in map space: ({end[0] + PATH_ORIGIN[0]}, {end[1] + PATH_ORIGIN[1]})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
