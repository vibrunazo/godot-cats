extends SceneTree

## Gameplay test harness (not shipped): Prankster mouse throws, cat frights and who is immune to them.
## Expected values come from the units' own stats, not fixed numbers.

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(20.0, true, false, true).timeout
	print("PLAYTEST PRANKSTER TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST PRANKSTER ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST PRANKSTER FAIL: ", label)


func _step_physics(frames: int) -> void:
	for i: int in range(frames):
		await physics_frame


## Loads a level as the current scene. `waves` replaces its wave list when given.
func _open_map(map_name: String, waves: Array = []) -> Node2D:
	if is_instance_valid(current_scene):
		current_scene.free()
	var map: Node2D = (load("res://scenes/maps/%s.tscn" % map_name) as PackedScene).instantiate() as Node2D
	if !waves.is_empty():
		map.wave_list = waves
	root.add_child(map)
	current_scene = map
	await _step_physics(5)
	return map


## Builds a cat and holds its fire until the test asks for an attack.
func _build(map: Node2D, cat_name: String, cell: Vector2i) -> Node2D:
	map.add_coins(100.0)
	map.action_pressed(cat_name, null)
	map.cat_building.global_position = Vector2(cell * 128 + Vector2i(64, 64))
	map.action_released(cat_name, null)
	var cat: Node2D = map.cats_dict.get(cell) as Node2D
	# with no known focus the cat never picks a target of its own
	cat.focus = 99
	return cat


## Puts one motionless mouse on the road and returns it.
func _spawn(map: Node2D, type: String, health: float, distance: float, armor: int = 0, young: int = 0) -> PathFollow2D:
	map.spawn_max = map.spawn_count + 1
	map.spawn_new_mouse(health, health, type, armor, young)
	var mice: Array[Node] = _mice(map)
	var mouse: PathFollow2D = mice[mice.size() - 1] as PathFollow2D
	mouse.max_health = health
	mouse.health = health
	mouse.speed = 0.0
	mouse.place_at(distance)
	return mouse


func _mice(map: Node2D) -> Array[Node]:
	return map.el_path.get_children().filter(func(n: Node) -> bool: return n.is_in_group("mice"))


func _finish() -> void:
	paused = false
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		current_scene = null
	await _step_physics(3)
	print("PLAYTEST PRANKSTER RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


## Physics frames a cucumber is in the air. Read at run time, since game classes need the autoloads.
func _flight_frames() -> int:
	var constants: Dictionary = (load("res://scenes/Cucumber.gd") as GDScript).get_script_constant_map()
	return int(float(constants["FLIGHT_TIME"]) * 60.0)


## Spawns a motionless Prankster whose next throw waits until the test asks for it.
func _prankster(map: Node2D, distance: float) -> PathFollow2D:
	var mouse: PathFollow2D = _spawn(map, "prankster", 5000.0, distance)
	mouse._throw_timer = 9999.0
	return mouse


## Lets the Prankster throw now and waits for the cucumber to land.
func _throw(mouse: PathFollow2D) -> void:
	mouse._throw_timer = 0.0
	await _step_physics(_flight_frames() + 6)


func _run() -> void:
	var quiet: Array = [{"start": 9999, "spawns": 1, "cooldown": 1.0, "size_min": 50, "size_max": 50}]
	var map: Node2D = await _open_map("Map08", quiet)
	var near_cell: Vector2i = Vector2i(4, 2)
	var near: float = map.el_path.curve.get_closest_offset(map.el_path.to_local(Vector2(near_cell * 128 + Vector2i(64, 64))))
	var prankster: PathFollow2D = _prankster(map, near)
	# shorter than in the game, so the test does not wait around
	prankster.fright_time = 1.2
	prankster.wary_time = 1.6
	await _step_physics(5)

	# Without a cat in reach he keeps his cucumber.
	await _throw(prankster)
	_check(prankster._throw_timer <= 0.0 and prankster.el_carried.visible, "he holds his cucumber while no cat is near")
	prankster._throw_timer = 9999.0

	var close: Node2D = _build(map, "Cat1", near_cell)
	var other: Node2D = _build(map, "Cat1", Vector2i(5, 2))
	var far: Node2D = _build(map, "Cat1", Vector2i(4, 4))
	_check(prankster.global_position.distance_to(far.global_position) > prankster.throw_range, "the third cat is out of reach")
	await _throw(prankster)
	_check(close.is_scared() and !other.is_scared() and !far.is_scared(), "he scares the nearest cat only")
	_check(prankster._throw_timer > prankster.throw_period - 2.0, "then waits before the next throw")
	_check(close.fright_timer <= prankster.fright_time and close.fright_timer > prankster.fright_time * 0.7, "the fright lasts as long as he says")

	# The next cucumber goes to the other cat, since the first one is wary.
	await _throw(prankster)
	_check(other.is_scared(), "the next throw picks a cat that is not wary")
	prankster._throw_timer = 9999.0
	await _step_physics(int(prankster.fright_time * 60.0) + 5)
	_check(!close.is_scared() and close.is_wary(), "the cat calms down but stays wary")
	_check(!close.scare(1.0, 1.0), "a wary cat cannot be scared again")
	await _step_physics(int(prankster.wary_time * 60.0) + 5)
	_check(!close.is_wary(), "wariness wears off")

	# A stunned Prankster does not throw.
	close.wary_timer = 0.0
	other.wary_timer = 0.0
	prankster.apply_stun(1.0)
	await _throw(prankster)
	_check(!close.is_scared() and !other.is_scared(), "a stunned prankster does not throw")
	await _step_physics(60)
	_check(close.is_scared(), "he throws once the stun is over")
	prankster._throw_timer = 9999.0

	# Selling the cat while the cucumber is in the air.
	close.fright_timer = 0.0
	close.wary_timer = 0.0
	prankster._throw_timer = 0.0
	await _step_physics(6)
	close.on_delete_confirm()
	await _step_physics(40)
	_check(!is_instance_valid(close), "selling a cat mid-throw is safe")
	prankster.end()

	# Staged picture: a cucumber landing among cats.
	for m: Node in _mice(map):
		m.end()
	var a: PathFollow2D = _prankster(map, near + 60.0)
	var b: PathFollow2D = _prankster(map, near - 150.0)
	_spawn(map, "regular", 90.0, near - 60.0)
	b._throw_timer = 1.0
	other.wary_timer = 0.0
	other.fright_timer = 0.0
	await _step_physics(5)
	a._throw_timer = 0.0
	await _step_physics(_flight_frames() + 14)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://captures/new/prankster_fright.png") == OK, "screenshot saved")
	await _finish()
