extends "res://tools/capture/map_playtest.gd"

## Gameplay test harness (not shipped): opens the level map on screens of different shapes and checks that everything
## on it can be seen and tapped, that its water and smoke move, and that a tap starts a level. Saves pictures of the map
## in captures/new.

## Phone, wide phone and tablet, in game pixels.
const SHAPES: Dictionary[String, Vector2] = {
	"phone": Vector2(1664.0, 768.0), "wide": Vector2(1877.0, 768.0), "tablet": Vector2(1664.0, 1248.0),
}


func _test_shapes() -> void:
	_win(6)
	var map: Node = await _open_map()
	for shape: String in SHAPES:
		var full: Vector2 = SHAPES[shape]
		var room: Vector2 = Vector2(DisplayServer.screen_get_size()) * 0.9
		var share: float = minf(1.0, minf(room.x / full.x, room.y / full.y)) if room.x > 0.0 else 1.0
		root.size = Vector2i(full * share)
		await create_timer(0.3).timeout
		var screen: Rect2 = root.get_visible_rect()
		_check(absf(screen.size.aspect() - full.aspect()) < 0.02, "%s: the window has the right shape" % shape)
		var ground: Rect2 = (map.get_node("Stage/Ground") as Control).get_global_rect()
		_check(ground.grow(0.5).encloses(screen), "%s: the painting covers the screen" % shape)
		var hidden: Array[String] = []
		var covered: Array[String] = []
		for level: String in _levels:
			var medal: Rect2 = _medal(map.get_stop(level))
			if not screen.encloses(medal):
				hidden.append(level)
			for path: String in ["BackButton", "Total", "UnlockButton"]:
				if (map.get_node(path) as Control).get_global_rect().intersects(medal):
					covered.append("%s by %s" % [level, path])
		_check(hidden.is_empty(), "%s: every stop is on the screen %s" % [shape, hidden])
		_check(covered.is_empty(), "%s: no button lies on a stop %s" % [shape, covered])
		await _shoot("map_%s" % shape)
	root.size = Vector2i(SHAPES["phone"] * 0.75)
	await create_timer(0.2).timeout


func _test_stops() -> void:
	_win(2)
	var map: Node = await _open_map()
	var next: Control = map.get_stop(_levels[2])
	_check(root.gui_get_focus_owner() == map.el_start and map.ready_level == _levels[2], "the map opens with the next job ready to start")
	await create_timer(0.8).timeout
	_check(next.el_glow.modulate.a > 0.3 and map.get_stop(_levels[0]).el_glow.modulate.a < 0.1, "only the stop where the van waits shines")
	var wrong: Array[String] = []
	var in_order: bool = true
	var seen: Array[String] = []
	var last: float = -1.0
	for level: String in _levels:
		var stop: Control = map.get_stop(level)
		var battle: Node = (load("res://scenes/maps/%s.tscn" % level) as PackedScene).instantiate()
		var offered: Array[String] = []
		offered.assign(battle.get("available_cats"))
		battle.free()
		var joining: Array[String] = offered.filter(func(cat: String) -> bool: return not seen.has(cat))
		seen.append_array(joining)
		var shown: Array[String] = []
		for cat: Node in stop.el_cats.get_children():
			shown.append(String(cat.name))
		if joining != shown:
			wrong.append("%s %s" % [level, joining])
		var place: float = map.el_road.curve.get_closest_offset(stop.get_point())
		in_order = in_order and place > last and map.el_road.curve.sample_baked(place).distance_to(stop.get_point()) < 12.0
		last = place
	_check(wrong.is_empty(), "every stop shows the cats that join there %s" % str(wrong))
	_check(in_order, "the road leads through the stops in the order of the levels")
	var overlaps: Array[String] = []
	for a: int in _levels.size():
		for b: int in range(a + 1, _levels.size()):
			if map.get_stop(_levels[a]).get_rect().intersects(map.get_stop(_levels[b]).get_rect()):
				overlaps.append(_levels[a] + _levels[b])
	_check(overlaps.is_empty(), "no two stops share a place to tap %s" % str(overlaps))
	for path: String in ["BackButton", "UnlockButton"]:
		var button: Button = map.get_node(path) as Button
		_check(button.flat and button.get_theme_constant("outline_size") > 0, "%s is flat, with an outline to stay readable" % path)


## Water and smoke move while the land stands still, and neither hides anything that matters.
func _test_wind_water_and_smoke() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_win(5)
	var map: Node = await _open_map()
	map.call("_park", _levels[5])
	# The strongest gust blows everywhere, so the check does not depend on when it looks.
	var wind: ShaderMaterial = (map.get_node("Stage/Ground") as TextureRect).material as ShaderMaterial
	var gust: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	gust.fill(Color.WHITE)
	var noise: Texture2D = wind.get_shader_parameter("noise")
	wind.set_shader_parameter("noise", ImageTexture.create_from_image(gust))
	var before: Image = await _look()
	await create_timer(0.6).timeout
	var after: Image = await _look()
	var chimneys: Array[Rect2] = []
	for smoke: Control in [map.get_node("Stage/SmokeCheese"), map.get_node("Stage/SmokeCabin")]:
		var mouth: Vector2 = smoke.position + Vector2(smoke.size.x / 2.0, smoke.size.y)
		chimneys.append(Rect2(mouth - Vector2(12.0, 40.0), Vector2(24.0, 30.0)))
	var moving: Dictionary[String, Rect2] = {"the lake": Rect2(610.0, 360.0, 60.0, 60.0), "the river": Rect2(790.0, 650.0, 30.0, 50.0),
		"the wheat": Rect2(600.0, 660.0, 100.0, 25.0), "a tree": Rect2(925.0, 1000.0, 40.0, 25.0), "a flower": Rect2(872.0, 974.0, 18.0, 14.0),
		"the smoke of the cheese shop": chimneys[0], "the smoke of the cabin": chimneys[1]}
	for what: String in moving:
		var moved: float = _difference(before, after, moving[what], map)
		_check(moved > 0.1, "%s moves (%.2f)" % [what, moved])
	var still: Dictionary[String, Rect2] = {"the lower bridge": Rect2(730.0, 890.0, 60.0, 35.0), "the barn": Rect2(560.0, 760.0, 60.0, 60.0), "the road": Rect2(1100.0, 925.0, 60.0, 15.0),
		"the grass beside a tree": Rect2(880.0, 1020.0, 16.0, 30.0), "the grass beside the wheat": Rect2(600.0, 622.0, 100.0, 14.0)}
	for what: String in still:
		var moved: float = _difference(before, after, still[what], map)
		_check(moved < 0.01, "%s stands still (%.2f)" % [what, moved])
	wind.set_shader_parameter("noise", noise)
	for smoke: Control in [map.get_node("Stage/SmokeCheese"), map.get_node("Stage/SmokeCabin")]:
		var area: Rect2 = Rect2(smoke.position, smoke.size)
		var covered: Array[String] = []
		for level: String in _levels:
			# The medallion itself, without the free corners of its square.
			if area.intersects(Rect2(map.get_stop(level).get_point() - Vector2(20.0, 20.0), Vector2(40.0, 40.0))):
				var with_smoke: Image = await _look()
				smoke.visible = false
				if _difference(with_smoke, await _look(), Rect2(map.get_stop(level).get_point() - Vector2(20.0, 20.0), Vector2(40.0, 40.0)), map) > 0.02:
					covered.append(level)
				smoke.visible = true
		_check(covered.is_empty(), "%s leaves the medallions free %s" % [smoke.name, covered])


func _test_taps() -> void:
	_win(2)
	var map: Node = await _open_map()
	await _click(_medal(map.get_stop(_levels[3])).get_center())
	await process_frame
	_check(current_scene.scene_file_path == MAIN, "a tap on a locked stop starts nothing")
	_check(map.el_locked_audio.playing, "but the padlock rattles")
	map.modulate.a = map.SHOWN_ENOUGH / 2.0
	await _click(_medal(map.get_stop(_levels[0])).get_center())
	await process_frame
	_check(current_scene.scene_file_path == MAIN, "a tap while the map fades in starts nothing")
	map.modulate.a = 1.0
	# The building stands above the medallion.
	await _click(_medal(map.get_stop(_levels[1])).get_center() - Vector2(0.0, 110.0))
	await create_timer(2.0).timeout
	_check(current_scene.scene_file_path == MAIN and map.ready_level == _levels[1], "a tap on an open stop's building brings the van, but does not start the level")
	await _click(map.el_start.get_global_transform() * (map.el_start.size / 2.0))
	await process_frame
	await process_frame
	_check(current_scene != null and current_scene.scene_file_path.contains(_levels[1]), "a tap on the start button does")


func _test() -> void:
	await _test_shapes()
	await _test_stops()
	await _test_wind_water_and_smoke()
	await _test_taps()
