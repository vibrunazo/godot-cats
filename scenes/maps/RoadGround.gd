@tool
extends Node2D

class_name RoadGround

## Lays the road of a level on the picture of its meadow and plants grass along the edge, so that blades hang over it instead of
## being cut off. It reads the road from the tiles of `road_tiles`, also while they are edited.
##
## The blades follow the same rules as those in the picture of the meadow, which `tools/ground/build.py` plants.

const CELL: float = 128.0
## How far from the road the game plants grass, over the bare foot that the road tiles bring, in pixels.
const BAND: float = 12.0
## Short blades stand this close: one on so many square pixels.
const SHORT_BLADES: float = 4.7
## One tuft on so many pixels of the edge, at most, and behind it on so many square pixels where the grass grows best.
const TUFTS: float = 2.6
const LUSH_TUFTS: float = 36.0
## Sizes of a blade, 1 is the usual one.
const SIZES: Array[float] = [0.8, 1.0, 1.2, 1.45]
## Blades in the sun are warmer, and the last ones of a tuft lighter.
const WARM: Vector3 = Vector3(0.14, 0.0, -0.14)
## The brightest a blade gets. Meshes keep colors up to 1, so they are divided by this and the node multiplies them again.
const BRIGHTEST: float = 1.4
## One group of daisies, clover or stones on so many square pixels, this far from the road.
const DETAILS: float = 27500.0
const DETAIL_ROOM: float = 16.0
## How often each kind of detail grows. The first three grow in groups.
const DETAIL_SHARES: Array[float] = [0.16, 0.16, 0.13, 0.14, 0.14, 0.09, 0.09, 0.09]
const FAR: float = 99.0

## What the road and the grass are made of. Without it the level keeps its plain tiles.
@export var kit: GroundKit:
	set(value):
		kit = value
		_lay_soon()
@export var road_tiles: TileMap
## The picture of the meadow, which the details are spread over.
@export var meadow: Sprite2D
## What stands on the ground, which daisies and stones leave room for.
@export var scenery: Scenery
## The part of the level where cats stand and mice walk, in pixels. Fewer details grow in its middle and beside it.
@export var field: Vector2 = Vector2(1408.0, 768.0)
## Another number plants other blades.
@export var random_seed: int = 7:
	set(value):
		random_seed = value
		_lay_soon()

## Cells with a road, in the order they are planted in, and which tile of the kit each has.
var cells: Array[Vector2i] = []
var kinds: Dictionary[Vector2i, int] = {}
var blade_count: int = 0

var _patchy: FastNoiseLite = FastNoiseLite.new()
var _lean: FastNoiseLite = FastNoiseLite.new()
## The sprigs of each cell, which several threads fill in.
var _beds: Array[Bed] = []
var _waiting: bool = false
var _until_look: float = 0.0
## The tiles of the road as they were laid.
var _laid_tiles: PackedInt32Array = PackedInt32Array()
## The scenery as it was then.
var _laid_scenery: PackedByteArray = PackedByteArray()
var _grass: MeshInstance2D = null


## The quads of the blades in one cell.
class Bed:
	var corners: PackedVector2Array = PackedVector2Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()

	func add(kit: GroundKit, numbers: PackedFloat32Array, which: int, root: Vector2, size: float, color: Color) -> void:
		var i: int = which * GroundKit.NUMBERS
		var left: float = root.x + numbers[i + 4] * size
		var top: float = root.y + numbers[i + 5] * size
		var right: float = left + numbers[i + 6] * size
		var bottom: float = top + numbers[i + 7] * size
		corners.append(Vector2(left, top))
		corners.append(Vector2(right, top))
		corners.append(Vector2(right, bottom))
		corners.append(Vector2(left, bottom))
		var u: float = numbers[i]
		var v: float = numbers[i + 1]
		var u_end: float = u + numbers[i + 2]
		var v_end: float = v + numbers[i + 3]
		uvs.append(Vector2(u, v))
		uvs.append(Vector2(u_end, v))
		uvs.append(Vector2(u_end, v_end))
		uvs.append(Vector2(u, v_end))
		for corner: int in range(4):
			colors.append(color)


func _ready() -> void:
	# Roads change only while somebody edits them.
	set_process(Engine.is_editor_hint())
	lay()


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look < 0.0:
		_until_look = 0.25
		follow_changes()


## Lays the road again if its tiles or the scenery changed. A TileMap does not tell when its cells do, so this has to look.
func follow_changes() -> void:
	if kit == null or road_tiles == null:
		return
	if road_tiles.get("layer_0/tile_data") != _laid_tiles or (scenery != null and scenery.tile_map_data != _laid_scenery):
		lay()


## Lays everything again at the end of the frame, once for many changes.
func _lay_soon() -> void:
	if _waiting or not is_node_ready():
		return
	_waiting = true
	lay.call_deferred()


## Reads the road, draws it and plants its edge.
func lay() -> void:
	_waiting = false
	cells.clear()
	kinds.clear()
	blade_count = 0
	if _grass != null:
		_grass.mesh = null
	queue_redraw()
	if kit == null or road_tiles == null:
		return
	_laid_tiles = road_tiles.get("layer_0/tile_data")
	if scenery != null:
		_laid_scenery = scenery.tile_map_data
	for cell: Vector2i in road_tiles.get_used_cells(0):
		var kind: int = kit.places.find(road_tiles.get_cell_atlas_coords(0, cell))
		if kind != -1:
			cells.append(cell)
			kinds[cell] = kind
	# Blades further down lie over those above them.
	cells.sort_custom(func(one: Vector2i, other: Vector2i) -> bool: return one.y < other.y or (one.y == other.y and one.x < other.x))
	for noise: FastNoiseLite in [_patchy, _lean]:
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_patchy.seed = random_seed
	_patchy.frequency = 1.0 / 90.0
	_lean.seed = random_seed + 1
	_lean.frequency = 1.0 / 350.0
	_beds.clear()
	for i: int in range(cells.size()):
		_beds.append(Bed.new())
	if not cells.is_empty():
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_plant_cell, cells.size()))
	_beds.append(_spread_details())
	_show_grass()
	_beds.clear()


func _draw() -> void:
	if kit == null:
		return
	# The sheet has two pixels for each of the game.
	var tile: float = CELL * 2.0
	var around: float = tile + 2.0 * kit.road_margin
	for cell: Vector2i in cells:
		var place: Vector2 = Vector2(kit.places[kinds[cell]] - kit.road_from) * around + Vector2.ONE * kit.road_margin
		draw_texture_rect_region(kit.road, Rect2(Vector2(cell) * CELL, Vector2.ONE * CELL), Rect2(place, Vector2.ONE * tile))


## How far a place is from the road, in pixels, below zero on it. Cells without a road are all far, since a road never comes
## closer than 24 pixels to the border of its cell, except where it leaves it.
func room_at(place: Vector2) -> float:
	var cell: Vector2i = Vector2i((place / CELL).floor())
	if not kinds.has(cell):
		return FAR
	return _room(kit.rooms[kinds[cell]], place - Vector2(cell) * CELL)


## The same within a cell, for the distances of its tile. Beyond its border the road goes on as it reaches it.
func _room(rooms: PackedByteArray, place: Vector2) -> float:
	var across: int = clampi(int(place.x / GroundKit.ROOM_STEP), 0, 63)
	var down: int = clampi(int(place.y / GroundKit.ROOM_STEP), 0, 63)
	return (rooms[down * 64 + across] - 128) * 0.25


## The value of `sun` or `lush` at a place. Beyond the picture of the meadow, which starts 32 pixels before the level, they are
## mirrored like the picture itself.
func _weather(values: PackedFloat32Array, place: Vector2) -> float:
	var column: int = clampi(int(pingpong(floorf(place.x / 32.0) + 1.5, kit.meadow_size.x)), 0, kit.meadow_size.x - 1)
	var row: int = clampi(int(pingpong(floorf(place.y / 32.0) + 1.5, kit.meadow_size.y)), 0, kit.meadow_size.y - 1)
	return values[row * kit.meadow_size.x + column]


## Spreads the values of a noise evenly enough from 0 to 1.
func _share(noise: FastNoiseLite, place: Vector2) -> float:
	return clampf(0.5 + noise.get_noise_2dv(place) * 0.75, 0.0, 1.0)


## A blade that points about this way.
func _pick(random: RandomNumberGenerator, way: float) -> int:
	var direction: int = posmod(roundi(way / TAU * GroundKit.WAYS), GroundKit.WAYS)
	return kit.nearest[direction * GroundKit.NEAREST + random.randi_range(0, GroundKit.NEAREST - 1)]


## Plants the grass along the road in one cell: short blades on the bare foot of the road tile and tufts along the edge, rooted in
## the grass. Tips may hang over the edge, but only a little.
func _plant_cell(index: int) -> void:
	var cell: Vector2i = cells[index]
	var bed: Bed = _beds[index]
	var corner: Vector2 = Vector2(cell) * CELL
	var kind: int = kinds[cell]
	var rooms: PackedByteArray = kit.rooms[kind]
	var edge: PackedFloat32Array = kit.edges[kind]
	var places: int = edge.size() / 4
	var blades: PackedFloat32Array = kit.blades
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = hash(Vector3i(cell.x, cell.y, random_seed))
	for i: int in range(int(kit.lengths[kind] * BAND / SHORT_BLADES)):
		var at: int = random.randi_range(0, places - 1) * 4
		var root: Vector2 = Vector2(edge[at], edge[at + 1]) - Vector2(edge[at + 2], edge[at + 3]) * random.randf() * BAND
		root += Vector2(random.randf() - 0.5, random.randf() - 0.5)
		var room: float = _room(rooms, root)
		if room < 0.5:
			continue
		var size: float = SIZES[random.randi_range(0, 1)]
		var blade: int = _pick(random, _share(_lean, corner + root) * TAU + random.randfn(0.0, 0.9))
		if _reaches(rooms, blades, blade, root, size, 1.25):
			var sun: float = _weather(kit.sun, corner + root)
			bed.add(kit, blades, blade, corner + root, size, _tint(room, sun, random.randf_range(0.78, 1.06), 0.5 + 0.3 * sun))
	# Each tuft: where it stands from top to bottom, its place in `edge`, how rich it is and how far back it stands.
	var tufts: Array[Vector4] = []
	for i: int in range(int(kit.lengths[kind] / TUFTS)):
		var at: int = random.randi_range(0, places - 1) * 4
		var rich: float = _share(_patchy, corner + Vector2(edge[at], edge[at + 1]))
		if random.randf() < 0.25 + 0.9 * pow(rich, 1.5):
			tufts.append(Vector4(edge[at + 1], at, rich, 0.0))
	for i: int in range(int(kit.lengths[kind] * BAND / LUSH_TUFTS)):
		var at: int = random.randi_range(0, places - 1) * 4
		var back: float = random.randf_range(1.5, BAND)
		var rich: float = _weather(kit.lush, corner + Vector2(edge[at] - edge[at + 2] * back, edge[at + 1] - edge[at + 3] * back))
		if random.randf() < pow(rich, 2.4):
			tufts.append(Vector4(edge[at + 1] - edge[at + 3] * back, at, rich, back))
	tufts.sort()
	for tuft: Vector4 in tufts:
		var at: int = int(tuft.y)
		var to_road: Vector2 = Vector2(edge[at + 2], edge[at + 3])
		var middle: Vector2 = Vector2(edge[at], edge[at + 1]) - to_road * tuft.w
		var fringe: bool = tuft.w == 0.0
		var sun: float = _weather(kit.sun, corner + middle)
		var count: int = int(random.randi_range(3, 5) + 2.0 * tuft.z) if fringe else int(random.randi_range(6, 10) + 5.0 * tuft.z)
		for i: int in range(count):
			var way: float = to_road.angle() + random.randfn(0.0, 0.6) if fringe else random.randf() * TAU
			var over: float = random.randf_range(1.0, 3.75) if fringe else 1.25
			# A blade that would reach too far over the road is swapped for a shorter one.
			for step: int in range(random.randi_range(0, 2) + int(tuft.z > 0.6), -1, -1):
				var size: float = SIZES[step]
				var blade: int = _pick(random, way)
				var tip: Vector2 = Vector2(blades[blade * GroundKit.NUMBERS + 10], blades[blade * GroundKit.NUMBERS + 11]) * size
				# Rooted as far back in the grass as it takes for only the tip to hang over the edge.
				var root: Vector2 = middle + Vector2(random.randfn(0.0, 0.375), random.randfn(0.0, 0.3))
				if fringe:
					root += to_road.orthogonal() * random.randfn(0.0, 1.1) - to_road * maxf(0.0, to_road.dot(tip) - over)
				if _room(rooms, root) > 0.5 and _reaches(rooms, blades, blade, root, size, over + 0.5):
					bed.add(kit, blades, blade, corner + root, size, _tint(tuft.w, sun, 0.86 + 0.34 * (i + 1) / count, 0.92))
					break


## Whether the middle and the tip of a blade hang at most `over` pixels over the edge.
func _reaches(rooms: PackedByteArray, blades: PackedFloat32Array, blade: int, root: Vector2, size: float, over: float) -> bool:
	var i: int = blade * GroundKit.NUMBERS
	return (
		_room(rooms, root + Vector2(blades[i + 8], blades[i + 9]) * size) > -over
		and _room(rooms, root + Vector2(blades[i + 10], blades[i + 11]) * size) > -over
	)


## The color of a blade: warm in the sun and where the dust of the road reaches. It is multiplied by its strength, as the picture
## of the blades is by its alpha. Otherwise the dark shadows around a blade get into its color when the game draws it smaller.
func _tint(room: float, sun: float, light: float, strength: float) -> Color:
	var warmth: float = clampf(1.0 - room / 30.0, 0.0, 1.0) * kit.dust + sun * 0.5
	var bright: Vector3 = (Vector3.ONE + WARM * warmth) * light * strength / BRIGHTEST
	return Color(bright.x, bright.y, bright.z, strength)


## Daisies, clover and stones all over the meadow. Few grow where the cats stand, and few beside the level, where the veil turns
## daisies into gray dots.
func _spread_details() -> Bed:
	var bed: Bed = Bed.new()
	if meadow == null or meadow.texture == null:
		return bed
	var area: Rect2 = meadow.get_transform() * meadow.get_rect()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = random_seed
	var plain: Color = Color(1.0 / BRIGHTEST, 1.0 / BRIGHTEST, 1.0 / BRIGHTEST)
	var covered: Dictionary[Vector2i, bool] = scenery.get_covered() if scenery != null else {} as Dictionary[Vector2i, bool]
	for i: int in range(int(area.get_area() / DETAILS)):
		var place: Vector2 = area.position + Vector2(random.randf(), random.randf()) * area.size
		var share: Vector2 = place / field
		var calm: bool = (absf(share.x - 0.5) < 0.25 and share.y > 0.2 and share.y < 0.8) or share.x > 1.0 or share.y > 1.0
		if (calm and random.randf() < 0.7) or room_at(place) < DETAIL_ROOM:
			continue
		var kind: int = random.rand_weighted(DETAIL_SHARES)
		for one: int in range(random.randi_range(2, 4) if kind < 3 else 1):
			var root: Vector2 = place + Vector2(random.randfn(0.0, 13.0), random.randfn(0.0, 11.0))
			if room_at(root) > DETAIL_ROOM * 0.5 and not covered.has(Vector2i((root / CELL).floor())):
				bed.add(kit, kit.details, kind, root, 1.0, plain)
	return bed


## Puts all blades into one mesh, which the game draws in one go.
func _show_grass() -> void:
	var corners: PackedVector2Array = PackedVector2Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	for bed: Bed in _beds:
		corners.append_array(bed.corners)
		uvs.append_array(bed.uvs)
		colors.append_array(bed.colors)
	blade_count = corners.size() / 4
	if blade_count == 0:
		return
	var order: PackedInt32Array = PackedInt32Array()
	order.resize(blade_count * 6)
	for i: int in range(blade_count):
		var first: int = i * 4
		var at: int = i * 6
		order[at] = first
		order[at + 1] = first + 1
		order[at + 2] = first + 2
		order[at + 3] = first
		order[at + 4] = first + 2
		order[at + 5] = first + 3
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = corners
	parts[Mesh.ARRAY_TEX_UV] = uvs
	parts[Mesh.ARRAY_COLOR] = colors
	parts[Mesh.ARRAY_INDEX] = order
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	if _grass == null:
		_grass = MeshInstance2D.new()
		var premultiplied: CanvasItemMaterial = CanvasItemMaterial.new()
		premultiplied.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		_grass.material = premultiplied
		_grass.self_modulate = Color(BRIGHTEST, BRIGHTEST, BRIGHTEST)
		add_child(_grass)
	_grass.texture = kit.plants
	_grass.mesh = mesh
