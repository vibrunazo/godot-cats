extends SceneTree

## Checks the grounds of the levels: a level with a picture of its ground shows its road exactly where the mice walk and cats
## cannot be built, and the picture reaches to the edge of every screen.

## Screens in pixels: a phone, a wide phone, a tablet, an opened folding phone and a wide computer screen.
const SCREENS: Array[Vector2i] = [
	Vector2i(2400, 1080), Vector2i(2520, 1080), Vector2i(2048, 1536), Vector2i(2176, 1812), Vector2i(2560, 1080)
]
## Pixels of a cell that are compared with the tiles, away from its edges, where blades hang over the road.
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
	var pictures: int = 0
	for level: String in levels:
		var map: Node2D = (load("res://scenes/maps/%s.tscn" % level) as PackedScene).instantiate() as Node2D
		root.add_child(map)
		await process_frame
		var ground: Sprite2D = map.get_node("Ground") as Sprite2D
		var tiles: CanvasItem = map.get_node("TileMap") as CanvasItem
		var order: Array[int] = []
		for part: String in ["TileMap", "TileRoad", "Ground", "bg-radial", "Traps", "Path2D", "Cheese"]:
			order.append(map.get_node(part).get_index())
		var sorted: Array[int] = order.duplicate()
		sorted.sort()
		_check(order == sorted, "%s: the ground lies under everything that stands on it %s" % [level, order])
		if ground.texture == null:
			_check(tiles.visible, "%s: without a picture the tiles show" % level)
		else:
			pictures += 1
			_check(!tiles.visible and !(map.get_node("TileRoad") as CanvasItem).visible, "%s: the tiles are not drawn under the picture" % level)
			_check_road(map, ground, level)
			_check_screens(map, ground, level)
		map.free()
	_check(pictures > 0, "levels with a picture of their ground: %d" % pictures)
	print("PLAYTEST GROUND ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


## Compares the color of each cell with that of the other cells of its kind: each has to be nearer to its own.
func _check_road(map: Node2D, ground: Sprite2D, level: String) -> void:
	var picture: Image = ground.texture.get_image()
	if picture.is_compressed():
		picture.decompress()
	var colors: Dictionary[Vector2i, Vector3] = {}
	var sums: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var counts: Array[int] = [0, 0]
	var size: Vector2i = Vector2i((Vector2(INSIDE, INSIDE) / ground.scale).round())
	for x: int in range(int(map.get("max_cell_x")) + 1):
		for y: int in range(int(map.get("max_cell_y")) + 1):
			var cell: Vector2i = Vector2i(x, y)
			var middle: Vector2 = (map.get_node("TileMap") as TileMap).map_to_local(cell)
			var corner: Vector2i = Vector2i(((middle - ground.position) / ground.scale).round()) - size / 2
			var sum: Vector3 = Vector3.ZERO
			var taken: int = 0
			for i: int in range(0, size.x, 3):
				for j: int in range(0, size.y, 3):
					var color: Color = picture.get_pixelv(corner + Vector2i(i, j))
					sum += Vector3(color.r, color.g, color.b)
					taken += 1
			colors[cell] = sum / taken
			var road: int = int(_is_road(map, cell))
			sums[road] += colors[cell]
			counts[road] += 1
	var wrong: Array[Vector2i] = []
	for cell: Vector2i in colors:
		var road: int = int(_is_road(map, cell))
		if colors[cell].distance_to(sums[road] / counts[road]) >= colors[cell].distance_to(sums[1 - road] / counts[1 - road]):
			wrong.append(cell)
	_check(counts[0] > 0 and counts[1] > 0 and wrong.is_empty(), "%s: the picture has the road of the tiles, %d cells of it, wrong: %s" % [level, counts[1], wrong])


func _is_road(map: Node2D, cell: Vector2i) -> bool:
	return (map.get_node("TileRoad") as TileMap).get_cell_source_id(0, cell) != -1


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
