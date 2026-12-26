extends "res://tools/capture/map_playtest.gd"

## Gameplay test harness (not shipped): checks that the van on the level map drives to a new job once and opens it, that
## it drives to a stop the player taps and brings the start button there, and that it looks right on the way.


func _test_van() -> void:
	_win(2)
	(load("res://scenes/UI/LevelMap.gd") as Script).set("newest_level", "")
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
	# There and back again.
	var places: Array = range(20, int(length) - 20, 5)
	var forth: int = places.size()
	places.append_array(range(20, int(length) - 20, 5))
	for i: int in range(places.size()):
		var distance: int = places[i] if i < forth else int(length) - places[i]
		if i == forth:
			last = -1
		map.van_turn = 0.0 if i < forth else 180.0
		map.call("_put_van", float(distance))
		van.call("_pose")
		var moves: Vector2 = map.el_road.curve.sample_baked(distance + 5.0) - map.el_road.curve.sample_baked(distance - 5.0)
		if i >= forth:
			moves = -moves
		var looks: Vector2 = Vector2(cos(deg_to_rad(van.heading)), -sin(deg_to_rad(van.heading)) * sin(van.ELEVATION))
		if absf(looks.angle_to(moves)) > van.STEEPEST + 0.1:
			off.append(distance)
		var view: int = van.el_paint.frame_coords.x + van.el_paint.frame_coords.y / van.PARTS * van.el_paint.hframes
		if last >= 0 and absi(wrapi(view - last, -van.HEADINGS / 2, van.HEADINGS / 2)) > 1:
			jumps.append(distance)
		last = view
		views[view] = true
		sign_wrong = sign_wrong or map.el_diner_sign.visible != (van.position.y < map.SIGN_POST_Y)
	_check(off.is_empty(), "the van looks where it drives %s" % str(off))
	_check(jumps.is_empty(), "it turns one picture at a time %s" % str(jumps))
	_check(views.size() > van.HEADINGS * 3 / 4, "it shows many sides on the way there and back (%d)" % views.size())
	map.van_turn = 0.0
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


## Whether the start button waits at a level, and at no other.
func _offers(map: Node, level: String) -> bool:
	var tip: Vector2 = map.el_start.position + map.START_TIP
	var alone: bool = true
	for other: String in _levels:
		alone = alone and map.get_stop(other).lit == (other == level)
	return map.ready_level == level and map.el_start.visible and tip.distance_to(map.get_stop(level).get_point()) < 70.0 and alone


## A tap on an open stop sends the van there. It lights up the stop and brings the start button, which starts the level.
func _test_travel() -> void:
	_win(5)
	(load("res://scenes/UI/LevelMap.gd") as Script).set("newest_level", "")
	var map: Node = await _open_map()
	_check(_offers(map, _levels[5]), "the level where the van waits can start")
	var home: Vector2 = map.el_van.position
	# Back around the corner.
	map.get_stop(_levels[2]).pressed.emit()
	_check(map.ready_level.is_empty() and not map.el_start.visible and not map.get_stop(_levels[5]).lit, "a tap on another stop takes the start button away")
	var off_road: float = 0.0
	var backwards: int = 0
	var moved: float = 0.0
	var waited: float = 0.0
	while map.ready_level.is_empty() and waited < 5.0:
		var place: Vector2 = map.el_van.position
		await process_frame
		var step: Vector2 = map.el_van.position - place
		off_road = maxf(off_road, map.el_van.position.distance_to(map.el_road.curve.get_closest_point(map.el_van.position)))
		var looks: Vector2 = Vector2(cos(deg_to_rad(map.el_van.heading)), -sin(deg_to_rad(map.el_van.heading)) * sin(map.el_van.ELEVATION))
		backwards += 1 if step.length() > 1.0 and looks.dot(step) < 0.0 else 0
		moved += step.length()
		waited += root.get_process_delta_time()
	_check(moved > home.distance_to(map.el_van.position) and off_road < 1.0, "the van drives there along the road")
	_check(backwards == 0, "it turns around instead of driving backwards (%d)" % backwards)
	_check(waited > 0.4 and waited < 2.0, "without a long wait (%.1f s)" % waited)
	_check(_offers(map, _levels[2]), "its arrival lights up the stop and brings the start button")
	await create_timer(0.8).timeout
	await _shoot("map_ready")
	_check(current_scene.scene_file_path == MAIN, "the level does not start by itself")
	_check(is_zero_approx(map.van_turn) and map.get_stop(_levels[2]).el_medal.scale.x > 1.05, "the van faces the stop, which has grown")
	map.get_stop(_levels[2]).pressed.emit()
	await process_frame
	await process_frame
	_check(current_scene.scene_file_path == MAIN and _offers(map, _levels[2]), "nor by a tap on the stop")
	map.el_start.pressed.emit()
	await process_frame
	await process_frame
	_check(current_scene != null and current_scene.scene_file_path.contains(_levels[2]), "the start button starts it")
	map = await _open_map()
	_check(_offers(map, _levels[2]) and map.el_van.position.distance_to(map.get_stop(_levels[2]).get_point()) < map.VAN_GAP + 10.0, "after the battle the van is still there")
	# The player changes their mind on the way.
	map.get_stop(_levels[4]).pressed.emit()
	await create_timer(0.3).timeout
	map.get_stop(_levels[1]).pressed.emit()
	await create_timer(0.3).timeout
	_check(map.chosen == _levels[1] and map.ready_level.is_empty(), "another stop on the way changes where it goes")
	# Too impatient for the drive.
	map.get_stop(_levels[1]).pressed.emit()
	_check(_offers(map, _levels[1]), "a second tap skips the drive")
	map.get_stop(_levels[4]).pressed.emit()
	map.call("_on_BackButton_pressed")
	await create_timer(1.8).timeout
	_check(current_scene.scene_file_path == MAIN and not map.visible and map.ready_level.is_empty(), "leaving the map stops the van")
	# A level won for the first time still leads to the next one.
	_progress.record_win(_levels[5], 1)
	map = await _open_map()
	_check(map.arriving == _levels[6] and not map.el_start.visible, "a new job calls the van from wherever it is")
	map.get_stop(_levels[6]).pressed.emit()
	await create_timer(1.0).timeout
	_check(_offers(map, _levels[6]) and not map.get_stop(_levels[6]).el_lock.visible, "its padlock comes off before the start button comes")


## The body rocks on its springs, slowly and never in step, while the wheels stay on the road.
func _test_springs() -> void:
	_win(2)
	var map: Node = await _open_map()
	var van: Node = map.el_van
	for driving: bool in [false, true]:
		van.driving = driving
		var heights: Array[float] = []
		var turns: Array[float] = []
		var fastest: float = 0.0
		# A minute, without waiting for it.
		for i: int in range(3600):
			var before: float = van.ride_speed
			van.call("_ride", 1.0 / 60.0)
			heights.append(van.ride)
			fastest = maxf(fastest, absf(van.ride_speed))
			if before > 0.0 and van.ride_speed <= 0.0:
				turns.append(i / 60.0)
		var pauses: Array[float] = []
		for i: int in range(1, turns.size()):
			pauses.append(turns[i] - turns[i - 1])
		var what: String = "driving" if driving else "parked"
		_check(heights.max() - heights.min() > 2.0 and heights.max() <= van.HIGHEST and heights.min() >= van.LOWEST, "%s: the body moves up and down, but not off its wheels (%.1f to %.1f)" % [what, heights.min(), heights.max()])
		_check(pauses.max() > 1.3 * pauses.min(), "%s: it is not in step (%.1f to %.1f s)" % [what, pauses.min(), pauses.max()])
		_check(fastest < 40.0, "%s: it is slow (%.0f pixels a second at most)" % [what, fastest])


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


func _test() -> void:
	await _test_van()
	await _test_van_view()
	await _test_travel()
	await _test_springs()
	await _test_sign()
