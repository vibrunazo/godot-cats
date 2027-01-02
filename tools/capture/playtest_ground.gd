extends SceneTree

## Checks the grounds of the levels: a level on a meadow shows its road exactly where the mice walk and cats cannot be built,
## with grass along its edge that hangs over it only a little, and the picture of the meadow reaches to the edge of every screen.

## Screens in pixels: a phone, a wide phone, a tablet, an opened folding phone and a wide computer screen.
const SCREENS: Array[Vector2i] = [
	Vector2i(2400, 1080), Vector2i(2520, 1080), Vector2i(2048, 1536), Vector2i(2176, 1812), Vector2i(2560, 1080)
]
## Pixels of a cell on the screen that are compared with the tiles, away from its edges, where blades hang over the road.
const INSIDE: int = 48

var _failures: int = 0


func _init() -> void:
	create_timer(50.0, true, false, true).timeout.connect(func() -> void:
		print("PLAYTEST GROUND TIMEOUT: process exceeded safety limit")
		quit(1))
	call_deferred("_run")


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST GROUND ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST GROUND FAIL: ", label)


func _run() -> void:
	var levels: Array[String] = (load("res://scripts/GameData.gd") as GDScript).get_script_constant_map()["LEVELS"]
	var meadows: int = 0
	for level: String in levels:
		var map: Node2D = (load("res://scenes/maps/%s.tscn" % level) as PackedScene).instantiate() as Node2D
		root.add_child(map)
		await process_frame
		var ground: Sprite2D = map.get_node("Ground") as Sprite2D
		var road: RoadGround = map.get_node("Road") as RoadGround
		var tiles: CanvasItem = map.get_node("TileMap") as CanvasItem
		var order: Array[int] = []
		for part: String in ["TileMap", "TileRoad", "Ground", "Road", "TileScenery", "bg-radial", "Traps", "Path2D", "Cheese"]:
			order.append(map.get_node(part).get_index())
		var sorted: Array[int] = order.duplicate()
		sorted.sort()
		_check(order == sorted, "%s: the ground lies under everything that stands on it %s" % [level, order])
		_check((ground.texture == null) == (road.kit == null), "%s: it has both a meadow and a road for it, or neither" % level)
		if ground.texture == null:
			_check(tiles.visible, "%s: without a meadow the tiles show" % level)
		else:
			meadows += 1
			_check(!tiles.visible and !(map.get_node("TileRoad") as CanvasItem).visible, "%s: the tiles are not drawn under the meadow" % level)
			_check_screens(map, ground, level)
			await _check_road(map, road, level)
			_check_grass(road, level)
			_check_change(map, road, level)
		map.free()
	_check(meadows > 0, "levels on a meadow: %d" % meadows)
	print("PLAYTEST GROUND ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


## Every tile of the road is laid, and on the screen each cell looks more like the others of its kind than like the other kind.
func _check_road(map: Node2D, road: RoadGround, level: String) -> void:
	var used: Array[Vector2i] = (map.get_node("TileRoad") as TileMap).get_used_cells(0)
	used.sort()
	var laid: Array[Vector2i] = road.cells.duplicate()
	laid.sort()
	_check(not used.is_empty() and laid == used, "%s: all %d tiles of the road are laid" % [level, used.size()])
	for layer: Node in map.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()
	# What stands on the ground has colors of its own. `playtest_scenery.gd` checks that none of it lies on the road.
	for thing: String in ["Cheese", "TileScenery"]:
		(map.get_node(thing) as CanvasItem).hide()
	await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	if picture == null:
		print("PLAYTEST GROUND: nothing is drawn without a screen, so the colors are not compared")
		return
	var view: Transform2D = root.get_screen_transform() * (map.get_node("TileMap") as TileMap).get_global_transform_with_canvas()
	var colors: Dictionary[Vector2i, Vector3] = {}
	var sums: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var counts: Array[int] = [0, 0]
	for x: int in range(int(map.get("max_cell_x")) + 1):
		for y: int in range(int(map.get("max_cell_y")) + 1):
			var cell: Vector2i = Vector2i(x, y)
			var middle: Vector2 = (map.get_node("TileMap") as TileMap).map_to_local(cell)
			var sum: Vector3 = Vector3.ZERO
			var taken: int = 0
			for i: int in range(-INSIDE / 2, INSIDE / 2, 3):
				for j: int in range(-INSIDE / 2, INSIDE / 2, 3):
					var pixel: Vector2i = Vector2i(view * (middle + Vector2(i, j)))
					if Rect2i(Vector2i.ZERO, picture.get_size()).has_point(pixel):
						var color: Color = picture.get_pixelv(pixel)
						sum += Vector3(color.r, color.g, color.b) / maxf(color.r + color.g + color.b, 0.01)
						taken += 1
			if taken == 0:
				continue
			colors[cell] = sum / taken
			var kind: int = int(_is_road(map, cell))
			sums[kind] += colors[cell]
			counts[kind] += 1
	var wrong: Array[Vector2i] = []
	for cell: Vector2i in colors:
		var kind: int = int(_is_road(map, cell))
		if colors[cell].distance_to(sums[kind] / counts[kind]) >= colors[cell].distance_to(sums[1 - kind] / counts[1 - kind]):
			wrong.append(cell)
	_check(counts[0] > 0 and counts[1] > 0 and wrong.is_empty(), "%s: the screen shows the road where the tiles have it, %d cells of it, wrong: %s" % [level, counts[1], wrong])


func _is_road(map: Node2D, cell: Vector2i) -> bool:
	return (map.get_node("TileRoad") as TileMap).get_cell_source_id(0, cell) != -1


## Where the middle of each blade is.
func _blades(road: RoadGround) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	for node: Node in road.get_children():
		var corners: PackedVector2Array = (node as MeshInstance2D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i: int in range(0, corners.size(), 4):
			found.append((corners[i] + corners[i + 2]) / 2.0)
	return found


func _check_grass(road: RoadGround, level: String) -> void:
	var near: int = 0
	var over: int = 0
	var furthest: float = 0.0
	var bare: Array[Vector2i] = road.cells.duplicate()
	for blade: Vector2 in _blades(road):
		var room: float = road.room_at(blade)
		near += int(room < RoadGround.BAND)
		over += int(room < 0.0)
		furthest = minf(furthest, room)
		if room < RoadGround.BAND:
			bare.erase(Vector2i((blade / RoadGround.CELL).floor()))
	_check(near > 0 and bare.is_empty(), "%s: grass grows along the whole road, %d blades, cells without: %s" % [level, near, bare])
	_check(over > 0 and furthest > -6.0, "%s: %d blades lean over the edge, at most %.1f pixels with their middle" % [level, over, -furthest])


## Another road gets its grass at once, which is what makes roads easy to edit, and the same road always the same grass.
func _check_change(map: Node2D, road: RoadGround, level: String) -> void:
	var before: PackedVector2Array = _blades(road)
	var tiles: TileMap = map.get_node("TileRoad") as TileMap
	var cell: Vector2i = road.cells[0]
	var place: Vector2i = tiles.get_cell_atlas_coords(0, cell)
	var source: int = tiles.get_cell_source_id(0, cell)
	tiles.erase_cell(0, cell)
	road.follow_changes()
	var left: int = 0
	for blade: Vector2 in _blades(road):
		left += int(Rect2(Vector2(cell) * RoadGround.CELL, Vector2.ONE * RoadGround.CELL).grow(-16.0).has_point(blade))
	_check(not road.cells.has(cell) and left < 20, "%s: a tile taken out of the road takes its grass along" % level)
	tiles.set_cell(0, cell, source, place)
	road.follow_changes()
	_check(_blades(road) == before, "%s: the same road grows the same grass again" % level)


func _check_screens(map: Node2D, ground: Sprite2D, level: String) -> void:
	var covered: Rect2 = ground.get_transform() * ground.get_rect()
	var bounds: Rect2 = map.get_node("Camera3D").get("bounds")
	var base: Vector2 = Vector2(
		float(ProjectSettings.get_setting("display/window/size/viewport_width")), float(ProjectSettings.get_setting("display/window/size/viewport_height"))
	)
	for screen: Vector2i in SCREENS:
		# As the stretch mode "expand" does it: the whole base size fits, and the longer side shows more.
		var seen: Vector2 = Vector2(screen) / minf(screen.x / base.x, screen.y / base.y)
		var needed: Rect2 = Rect2(bounds.position, bounds.size.max(seen)).grow(8.0)
		_check(covered.encloses(needed), "%s: the picture covers a screen of %s, which shows %s" % [level, screen, seen.round()])
