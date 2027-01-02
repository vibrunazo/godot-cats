extends SceneTree

## Checks the scenery of the levels: nothing lies on the road, cats can stand on flat things but not on solid ones, also where a
## thing covers several cells, and the daisies and stones that the game scatters leave room for it.

var _failures: int = 0


func _init() -> void:
	create_timer(40.0, true, false, true).timeout.connect(func() -> void:
		print("PLAYTEST SCENERY TIMEOUT: process exceeded safety limit")
		quit(1))
	call_deferred("_run")


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST SCENERY ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST SCENERY FAIL: ", label)


func _run() -> void:
	var levels: Array[String] = (load("res://scripts/GameData.gd") as GDScript).get_script_constant_map()["LEVELS"]
	var furnished: int = 0
	for level: String in levels:
		var map: Node2D = (load("res://scenes/maps/%s.tscn" % level) as PackedScene).instantiate() as Node2D
		root.add_child(map)
		current_scene = map
		await process_frame
		var scenery: Scenery = map.get_node("TileScenery") as Scenery
		if not scenery.get_used_cells().is_empty():
			furnished += 1
			_check_places(map, scenery, level)
			_check_building(map, scenery, level)
			_check_details(map, scenery, level)
		map.free()
	_check(furnished > 0, "levels with scenery: %d" % furnished)
	print("PLAYTEST SCENERY ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check_places(map: Node2D, scenery: Scenery, level: String) -> void:
	var covered: Dictionary[Vector2i, bool] = scenery.get_covered()
	var road: TileMap = map.get_node("TileRoad") as TileMap
	var on_road: Array = covered.keys().filter(func(cell: Vector2i) -> bool: return road.get_cell_source_id(0, cell) != -1)
	_check(on_road.is_empty(), "%s: nothing lies on the road %s" % [level, on_road])
	var size: int = 0
	for cell: Vector2i in scenery.get_used_cells():
		var atlas: TileSetAtlasSource = scenery.tile_set.get_source(scenery.get_cell_source_id(cell)) as TileSetAtlasSource
		var tile: Vector2i = atlas.get_tile_size_in_atlas(scenery.get_cell_atlas_coords(cell))
		size += tile.x * tile.y
		# The picture of a thing begins at the corner of its first cell, however many it covers.
		var middle: Vector2 = scenery.transform * scenery.map_to_local(cell) - Vector2(scenery.get_cell_tile_data(cell).texture_origin) * scenery.scale
		if not (middle - Vector2(tile) * 64.0).is_equal_approx(Vector2(cell) * 128.0):
			_check(false, "%s: the thing at %s shows on the cells it covers" % [level, cell])
	_check(size == covered.size(), "%s: no two things share a cell, %d covered" % [level, size])


## Tries to put a cat on one cell of each kind, the way a player does.
func _check_building(map: Node2D, scenery: Scenery, level: String) -> void:
	map.call("add_coins", 9999)
	var covered: Dictionary[Vector2i, bool] = scenery.get_covered()
	var inside: Array = covered.keys().filter(func(cell: Vector2i) -> bool: return map.call("is_inside_map", cell))
	var wrong: Array = inside.filter(func(cell: Vector2i) -> bool: return map.call("can_build", Vector2(cell) * 128.0 + Vector2(64, 64)) == covered[cell])
	_check(wrong.is_empty(), "%s: cats can stand on everything flat and on nothing solid, %d cells %s" % [level, inside.size(), wrong])
	for solid: bool in [true, false]:
		var cells: Array = inside.filter(func(cell: Vector2i) -> bool: return covered[cell] == solid)
		if cells.is_empty():
			continue
		# The last cell of a thing that covers several is the one that is easy to forget.
		var cell: Vector2i = cells.back()
		map.call("action_pressed", "Cat1", null)
		(map.get("cat_building") as Node2D).global_position = Vector2(cell) * 128.0 + Vector2(64, 64)
		map.call("action_released", "Cat1", null)
		var built: bool = is_instance_valid((map.get("cats_dict") as Dictionary).get(cell))
		_check(built != solid, "%s: a cat put on something %s at %s %s" % [level, "solid" if solid else "flat", cell, "stays" if built else "is sent away"])


func _check_details(map: Node2D, scenery: Scenery, level: String) -> void:
	var road: RoadGround = map.get_node("Road") as RoadGround
	if road.kit == null:
		return
	var covered: Dictionary[Vector2i, bool] = scenery.get_covered()
	var bed: RoadGround.Bed = road.call("_spread_details")
	var hidden: int = 0
	for i: int in range(0, bed.corners.size(), 4):
		var middle: Vector2 = (bed.corners[i] + bed.corners[i + 2]) / 2.0
		hidden += int(covered.has(Vector2i((middle / 128.0).floor())))
	_check(hidden == 0 and not bed.corners.is_empty(), "%s: no small flower grows on the scenery, %d beside it" % [level, bed.corners.size() / 4])
	# Without the scenery they grow there again, as soon as somebody takes it away in the editor.
	scenery.clear()
	road.follow_changes()
	var more: RoadGround.Bed = road.call("_spread_details")
	_check(more.corners.size() >= bed.corners.size(), "%s: they come back when it is taken away, %d" % [level, more.corners.size() / 4])
