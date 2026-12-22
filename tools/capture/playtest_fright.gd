extends SceneTree

## Gameplay test harness (not shipped): how cats react to a fright, and who does not notice it.
## Expected values come from the units' own stats, not fixed numbers.

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(20.0, true, false, true).timeout
	print("PLAYTEST FRIGHT TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST FRIGHT ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST FRIGHT FAIL: ", label)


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
	print("PLAYTEST FRIGHT RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _run() -> void:
	var quiet: Array = [{"start": 9999, "spawns": 1, "cooldown": 1.0, "size_min": 50, "size_max": 50}]
	var map: Node2D = await _open_map("Map08", quiet)
	# eating a few mice must not win the level, which would pause the game
	map.total_worth = 1000.0
	var near_cell: Vector2i = Vector2i(4, 2)
	var near: float = map.el_path.curve.get_closest_offset(map.el_path.to_local(Vector2(near_cell * 128 + Vector2i(64, 64))))
	var close: Node2D = _build(map, "Cat1", near_cell)
	var other: Node2D = _build(map, "Cat1", Vector2i(5, 2))
	var mouse: PathFollow2D = _spawn(map, "regular", 5000.0, near)
	await _step_physics(5)

	# A frightened cat holds its attacks, then goes back to its usual pace.
	var shots: Array[int] = [0]
	close.connect("shot", func(_b: Node) -> void: shots[0] += 1)
	other.focus = 99
	close.focus = 0
	close.search_new_target()
	await _step_physics(int(close.cooldown * 60.0 * 1.5))
	_check(shots[0] > 0, "the cat attacks")
	close.wary_timer = 0.0
	close.scare(1.6, 0.5)
	await _step_physics(2)
	shots[0] = 0
	await _step_physics(86)
	_check(shots[0] == 0 and close.target == null, "a frightened cat does not attack")
	var frames: int = int(close.cooldown * 60.0 * 4.0)
	await _step_physics(frames)
	_check(shots[0] >= 3 and shots[0] <= 5, "afterwards it attacks at its usual pace (%d shots in 4 cooldowns)" % shots[0])
	close.focus = 99
	close.target = null
	await _step_physics(60)

	close.on_delete_confirm()
	mouse.end()
	await _step_physics(3)

	# A Diva nearby shortens the fright.
	other.wary_timer = 0.0
	other.fright_timer = 0.0
	var diva: Node2D = _build(map, "Cat8", Vector2i(6, 2))
	other.scare(2.0, 1.0)
	_check(other.fright_timer < 2.0 and is_equal_approx(other.fright_timer, 2.0 * diva.cheer_fright), "a cheered cat recovers sooner")

	# A Fat Cat that is eating or asleep does not notice, and still finishes its meal.
	var fat: Node2D = _build(map, "Cat3", near_cell)
	var meal: PathFollow2D = _spawn(map, "regular", 60.0, near)
	await _step_physics(5)
	fat.focus = 0
	fat.search_new_target()
	var waited: int = 0
	while fat.state != fat.State.EAT and waited < 180:
		await physics_frame
		waited += 1
	_check(fat.state == fat.State.EAT and !fat.scare(2.0, 1.0), "a Fat Cat with a mouthful does not notice")
	waited = 0
	while fat.get_node("AnimationPlayer").current_animation != "sleeping" and waited < 300:
		await physics_frame
		waited += 1
	_check(fat.get_node("AnimationPlayer").current_animation == "sleeping" and !fat.scare(2.0, 1.0), "nor does a sleeping one")
	_check(!is_instance_valid(meal), "its meal is finished")

	# A bite cut short by a fright lets the mouse go and works again later.
	fat.on_delete_confirm()
	await _step_physics(3)
	fat = _build(map, "Cat3", near_cell)
	fat.up_cooldown(70.0)
	meal = _spawn(map, "regular", 60.0, near)
	await _step_physics(5)
	fat.focus = 0
	fat.search_new_target()
	await _step_physics(3)
	_check(fat.state == fat.State.ATTACK and fat.scare(1.0, 1.0), "a Fat Cat can be scared before it bites")
	await _step_physics(50)
	_check(is_instance_valid(meal) and meal.is_ready(), "the mouse gets away")
	await _step_physics(int(fat.get_cooldown() * 60.0) + 60)
	_check(!is_instance_valid(meal) or !meal.is_ready(), "the Fat Cat bites again later")

	await _finish()
