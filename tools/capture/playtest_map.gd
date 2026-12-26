extends SceneTree

## Gameplay test harness (not shipped): opens the level map on screens of different shapes and checks that everything
## on it can be seen and tapped, that the van drives to the next job once and opens it, and that a tap starts a level.
## Saves pictures of the map in captures/new.

const MAIN: String = "res://scenes/maps/MainScene.tscn"
## Phone, wide phone and tablet, in game pixels.
const SHAPES: Dictionary[String, Vector2] = {
	"phone": Vector2(1664.0, 768.0), "wide": Vector2(1877.0, 768.0), "tablet": Vector2(1664.0, 1248.0),
}

var _failures: int = 0
var _progress: Node
var _config: Node
var _levels: Array[String] = []


func _init() -> void:
	_safety_limit()
	call_deferred("_run")


func _safety_limit() -> void:
	await create_timer(50.0, true, false, true).timeout
	print("PLAYTEST MAP TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST MAP ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST MAP FAIL: ", label)


func _shoot(file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/new"))
	root.get_texture().get_image().save_png("res://captures/new/%s.png" % file)


## Opens the title as the current scene and then its map, which has finished fading in.
func _open_map() -> Node:
	if current_scene != null:
		current_scene.free()
	var main: Node = (load(MAIN) as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	main.call("_on_MainMenu_play_pressed")
	while (main.get_node("Anim") as AnimationPlayer).is_playing():
		await process_frame
	return main.get("el_map")


func _click(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame


## Where a stop's medallion is on the screen, with its stars.
func _medal(stop: Control) -> Rect2:
	var middle: Vector2 = stop.el_medal.get_global_transform() * Vector2.ZERO
	return Rect2(middle - Vector2(42.0, 40.0), Vector2(84.0, 94.0))


func _win(count: int) -> void:
	_progress.reset()
	for i: int in range(count):
		_progress.record_win(_levels[i], 1 + (i * 2 + 2) % 3)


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
	_check(root.gui_get_focus_owner() == next, "the map opens with the next job chosen")
	await create_timer(0.8).timeout
	_check(next.el_glow.modulate.a > 0.3 and map.get_stop(_levels[0]).el_glow.modulate.a < 0.1, "only the chosen stop shines")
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
		if joining != stop.cats:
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


func _test_van() -> void:
	_win(2)
	(load("res://scenes/UI/LevelMap.gd") as Script).set("van_level", "")
	var map: Node = await _open_map()
	_check(map.van_tween == null and map.arriving.is_empty(), "the van waits when the map opens for the first time")
	var before: Vector2 = map.el_van.position
	_check(before.distance_to(map.get_stop(_levels[2]).get_point()) < map.VAN_GAP + 10.0, "beside the next job")
	_progress.record_win(_levels[2], 2)
	map = await _open_map()
	var goal: Control = map.get_stop(_levels[3])
	_check(map.el_van.position.distance_to(before) < 40.0, "after a win it starts where it was")
	_check(goal.el_lock.visible and not goal.disabled and _progress.is_unlocked(_levels[3]), "the new job keeps its padlock until the van comes")
	await _shoot("map_start")
	var off_road: float = 0.0
	var moves: int = 0
	var waited: float = 0.0
	while not map.arriving.is_empty() and waited < 5.0:
		var place: Vector2 = map.el_van.position
		off_road = maxf(off_road, place.distance_to(map.el_road.curve.get_closest_point(place)))
		await process_frame
		waited += root.get_process_delta_time()
		moves += 1 if map.el_van.position != place else 0
	_check(moves > 10 and off_road < 1.0, "it drives along the road")
	_check(map.arriving.is_empty() and not goal.el_lock.visible and goal.el_number.visible, "and opens the padlock when it arrives")
	_check(goal.get_point().distance_to(map.el_van.position) < map.VAN_GAP + 10.0, "it stops beside the new job")
	await create_timer(0.8).timeout
	_check(goal.el_plate.scale.is_equal_approx(Vector2.ONE) and not map.el_drive_audio.playing, "and everything comes to rest")
	await _shoot("map_arrived")
	map = await _open_map()
	_check(map.arriving.is_empty() and not map.el_drive_audio.playing, "it does not drive there twice")
	_progress.record_win(_levels[3], 1)
	map = await _open_map()
	await create_timer(0.6).timeout
	current_scene.call("_on_LevelMap_back_pressed")
	await create_timer(0.7).timeout
	_check(not map.visible, "the title can be reached while the van drives")
	current_scene.call("_on_MainMenu_play_pressed")
	await create_timer(0.7).timeout
	_check(map.get_stop(_levels[4]).el_number.visible, "and the job is open when the map comes back")
	_win(4)
	map = await _open_map()
	_progress.reset()
	map.open()
	_check(map.el_van.position.distance_to(map.get_stop(_levels[0]).get_point()) < map.VAN_GAP + 10.0, "starting over puts the van at the first job")


## The van is painted from many sides: along the whole road it has to show the one it drives towards.
func _test_van_view() -> void:
	_win(2)
	var map: Node = await _open_map()
	var van: Node = map.el_van
	var length: float = map.el_road.curve.get_baked_length()
	_check(map.road_headings.size() == map.el_road.curve.point_count, "every point of the road has a direction")
	var off: Array[int] = []
	var jumps: Array[int] = []
	var views: Dictionary[int, bool] = {}
	var sign_wrong: bool = false
	var last: int = -1
	for distance: int in range(20, int(length) - 20, 5):
		map.call("_put_van", float(distance))
		van.call("_pose")
		var moves: Vector2 = map.el_road.curve.sample_baked(distance + 5.0) - map.el_road.curve.sample_baked(distance - 5.0)
		var looks: Vector2 = Vector2(cos(deg_to_rad(van.heading)), -sin(deg_to_rad(van.heading)) * sin(van.ELEVATION))
		if absf(looks.angle_to(moves)) > van.STEEPEST + 0.1:
			off.append(distance)
		var view: int = van.el_paint.frame_coords.x
		if last >= 0 and absi(view - last) > 1:
			jumps.append(distance)
		last = view
		views[view] = true
		sign_wrong = sign_wrong or map.el_diner_sign.visible != (van.position.y < map.SIGN_POST_Y)
	_check(off.is_empty(), "the van looks where it drives %s" % str(off))
	_check(jumps.is_empty(), "it turns one picture at a time %s" % str(jumps))
	_check(views.size() > van.el_paint.hframes / 2, "it shows many sides on the way (%d)" % views.size())
	_check(not sign_wrong, "it drives behind the diner's sign")
	# Its parts move on their own: the body on the wheels while it drives, the tail while it waits.
	for moving: bool in [true, false]:
		van.call("depart" if moving else "park")
		var body: Dictionary[Vector2, bool] = {}
		var wheels: Dictionary[Vector2, bool] = {}
		var tail: Dictionary[float, bool] = {}
		for i: int in range(40):
			await process_frame
			body[van.el_body.position.snapped(Vector2.ONE * 0.05)] = true
			wheels[van.el_wheels.position] = true
			tail[snappedf(van.el_tail.rotation, 0.005)] = true
		_check(wheels.size() == 1 and tail.size() > 3, "the tail wags and the wheels stay on the road, %s" % ("driving" if moving else "parked"))
		if moving:
			_check(body.size() > 3, "the body bounces while it drives")
	var cats_in_front: bool = map.el_front.get_index() > van.get_index()
	for level: String in _levels:
		cats_in_front = cats_in_front and map.get_stop(level).el_cats.get_parent() == map.el_front
	_check(cats_in_front, "it drives behind the cats beside the road")


## Largest difference between two pictures of the screen inside a rectangle of the map, from 0 to 1.
func _difference(one: Image, other: Image, area: Rect2, map: Node) -> float:
	var on_screen: Rect2 = map.el_stage.get_global_transform() * area
	var share: Vector2 = Vector2(one.get_size()) / root.get_visible_rect().size
	var largest: float = 0.0
	for y: int in range(ceili(on_screen.position.y * share.y), floori(on_screen.end.y * share.y)):
		for x: int in range(ceili(on_screen.position.x * share.x), floori(on_screen.end.x * share.x)):
			var a: Color = one.get_pixel(x, y)
			var b: Color = other.get_pixel(x, y)
			largest = maxf(largest, maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))))
	return largest


func _look() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


## Takes pictures of the diner's sign with the van behind it, since the order of the nodes does not tell what is seen.
func _test_sign() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_win(5)
	var map: Node = await _open_map()
	map.call("_park", _levels[5])
	map.el_van.el_anim.stop()
	# The board, without its rim.
	var board: Rect2 = Rect2(map.el_diner_sign.position + Vector2(11.0, 10.0), Vector2(66.0, 30.0))
	var worst: float = 0.0
	var without_layer: float = 0.0
	for distance: int in range(20, int(map.el_road.curve.get_baked_length()) - 20, 12):
		map.call("_put_van", float(distance))
		if absf(map.el_van.position.x - board.get_center().x) > 90.0 or map.el_van.position.y < 640.0:
			continue
		map.el_van.visible = false
		var empty: Image = await _look()
		map.el_van.visible = true
		worst = maxf(worst, _difference(empty, await _look(), board, map))
		map.el_front.visible = false
		without_layer = maxf(without_layer, _difference(empty, await _look(), board, map))
		map.el_front.visible = true
	_check(without_layer > 0.2, "the van passes the diner's sign (%.2f)" % without_layer)
	_check(worst < 0.03, "nothing of the van shows on the sign (%.2f)" % worst)


## Water and smoke move while the land stands still, and neither hides anything that matters.
func _test_water_and_smoke() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_win(5)
	var map: Node = await _open_map()
	map.call("_park", _levels[5])
	var before: Image = await _look()
	await create_timer(0.6).timeout
	var after: Image = await _look()
	var chimneys: Array[Rect2] = []
	for smoke: Control in [map.get_node("Stage/SmokeCheese"), map.get_node("Stage/SmokeCabin")]:
		var mouth: Vector2 = smoke.position + Vector2(smoke.size.x / 2.0, smoke.size.y)
		chimneys.append(Rect2(mouth - Vector2(12.0, 40.0), Vector2(24.0, 30.0)))
	var moving: Dictionary[String, Rect2] = {"the lake": Rect2(610.0, 360.0, 60.0, 60.0), "the river": Rect2(790.0, 650.0, 30.0, 50.0),
		"the smoke of the cheese shop": chimneys[0], "the smoke of the cabin": chimneys[1]}
	for what: String in moving:
		var moved: float = _difference(before, after, moving[what], map)
		_check(moved > 0.1, "%s moves (%.2f)" % [what, moved])
	var still: Dictionary[String, Rect2] = {"the lower bridge": Rect2(730.0, 890.0, 60.0, 35.0), "the meadow": Rect2(900.0, 605.0, 50.0, 30.0)}
	for what: String in still:
		var moved: float = _difference(before, after, still[what], map)
		_check(moved < 0.01, "%s stands still (%.2f)" % [what, moved])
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
	await process_frame
	await process_frame
	_check(current_scene != null and current_scene.scene_file_path.contains(_levels[1]), "a tap on an open stop's building starts its level")


func _run() -> void:
	_progress = root.get_node("Progress")
	_config = root.get_node("Config")
	_levels.assign(root.get_node("GameData").LEVELS)
	_config.set_language("pt_BR")
	await _test_shapes()
	await _test_stops()
	await _test_van()
	await _test_van_view()
	await _test_sign()
	await _test_water_and_smoke()
	await _test_taps()
	print("PLAYTEST MAP RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
