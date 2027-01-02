@tool
extends Resource

class_name GroundKit

## What `RoadGround` lays a road and plants its edge from. `tools/ground/build.py` writes it, together with the pictures.

## Numbers per blade or detail in `blades` and `details`: its place in `plants` (x, y, width and height, 1 is the whole picture),
## its top left corner from the root, its size, its middle and its tip from the root. In pixels of the game.
const NUMBERS: int = 12
## Pixels of the game per distance in `rooms`.
const ROOM_STEP: float = 2.0
## Directions in `nearest`, and blades for each.
const WAYS: int = 64
const NEAREST: int = 8

## The road tiles, each with a margin around it.
@export var road: Texture2D
@export var road_margin: int = 4
## The tile of `TileRoad` that is the first one in `road`.
@export var road_from: Vector2i = Vector2i(0, 2)
## All blades and details in one picture.
@export var plants: Texture2D
## The road tiles there are, by their place in the sheet of `TileRoad`. The next three have an entry for each.
@export var places: Array[Vector2i] = []
## The distance to the road over a cell, row by row: 128 is its edge, 4 more is a pixel of the game further into the grass.
@export var rooms: Array[PackedByteArray] = []
## Places along the edge of the road in a cell, in a random order: x, y, and the way to the road as x and y.
@export var edges: Array[PackedFloat32Array] = []
## How long the edge in a cell is, in pixels of the game.
@export var lengths: PackedFloat32Array = PackedFloat32Array()
@export var blades: PackedFloat32Array = PackedFloat32Array()
@export var details: PackedFloat32Array = PackedFloat32Array()
## For each direction the blades that point there best.
@export var nearest: PackedInt32Array = PackedInt32Array()
## How sunny the meadow is, from 0 to 1, for every 32 pixels of the game.
@export var sun: PackedFloat32Array = PackedFloat32Array()
## How well the grass grows there, in the same places.
@export var lush: PackedFloat32Array = PackedFloat32Array()
@export var meadow_size: Vector2i = Vector2i.ONE
## How much warmer the dust of the road makes the blades beside it, from 0 to 1.
@export var dust: float = 0.35
