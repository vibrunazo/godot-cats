extends SceneTree

## Gameplay test harness (not shipped): Mother Rat (`MouseMother`) and how her young are counted
## for every way she can leave the road, so a level still ends exactly when its last mouse does.

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(20.0, true, false, true).timeout
	print("PLAYTEST MOTHER TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST MOTHER ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST MOTHER FAIL: ", label)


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
	print("PLAYTEST MOTHER RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _kill(mouse: Node) -> void:
	var blow: Node2D = Node2D.new()
	blow.set_script(load("res://scenes/Bullet.gd"))
	blow.damage = 99999.0
	mouse.on_hit(blow)
	blow.free()


func _run() -> void:
	var quiet: Array = [{"start": 9999, "spawns": 1, "cooldown": 1.0, "size_min": 50, "size_max": 50}]
	var map: Node2D = await _open_map("Map07", quiet)
	map.total_worth = 99999.0

	# Killed: her young run free, and only she has been paid for so far.
	var mother: PathFollow2D = _spawn(map, "mother", 150.0, 700.0, 0, 5)
	mother.speed = 40.0
	var pup_worth: float = mother.get_young_worth() / mother.young_count
	await _step_physics(5)
	_check(mother._riders.size() == mother.young_count, "she shows one rider per young")
	var coins: float = map.coins
	var kills: int = map.kill_count
	var fell_at: float = mother.t
	_kill(mother)
	var pups: Array[Node] = _mice(map).filter(func(m: Node) -> bool: return m != mother)
	_check(pups.size() == 5 and mother._riders.is_empty(), "killing her lets every young loose")
	_check(pups.all(func(p: Node) -> bool: return p.t <= fell_at and p.t > fell_at - 100.0), "they appear where she fell")
	_check(pups.all(func(p: Node) -> bool: return p.speed > mother.speed), "they run faster than she did")
	_check(is_equal_approx(map.coins, coins + mother.worth) and map.kill_count == kills + 1, "only her own worth is paid at first")
	for p: Node in pups:
		_kill(p)
	_check(is_equal_approx(map.coins, coins + mother.worth + 5 * pup_worth) and map.kill_count == kills + 6, "each young pays when killed")

	# Armor comes off before she can drop anyone.
	var armored: PathFollow2D = _spawn(map, "mother", 150.0, 700.0, 1, 5)
	_kill(armored)
	_check(armored.alive and armored.young_count == 5 and armored.get_armor_scales() == 0, "armor protects the family")
	armored.end()

	# Swallowed by a Fat Cat: nobody escapes and the whole family is paid for.
	var cat: Node2D = _build(map, "Cat3", Vector2i(5, 2))
	cat.set_physics_process(false)
	var near: float = map.el_path.curve.get_closest_offset(map.el_path.to_local(cat.global_position))
	var eaten: PathFollow2D = _spawn(map, "mother", 150.0, near, 0, 5)
	await _step_physics(5)
	coins = map.coins
	kills = map.kill_count
	var alive_before: int = _mice(map).size()
	cat.locked_target = eaten
	cat.grab_target()
	_check(eaten.is_grabbed() and _mice(map).size() == alive_before - 1, "a Fat Cat swallows the whole family")
	_check(is_equal_approx(map.coins, coins + eaten.worth + 5 * pup_worth) and map.kill_count == kills + 6, "swallowed young are paid for")

	# At the cheese she steals for everyone she carries.
	var thief: PathFollow2D = _spawn(map, "mother", 150.0, 10.0, 0, 5)
	var life: float = map.life
	var stolen: int = map.stolen_count
	var family_worth: float = thief.worth + 5 * pup_worth
	thief.speed = 40.0
	thief.place_at(map.el_path.curve.get_baked_length() - 2.0)
	await _step_physics(20)
	_check(is_equal_approx(map.life, life - family_worth) and map.stolen_count == stolen + 6, "young still aboard steal cheese too")

	# A full small level: counted up front, not won early, and won on the last mouse. Tiny mice make the
	# total fractional, with kills and thefts split so that rounding each one separately would fall short.
	var waves: Array = [
		{"start": 0.05, "spawns": 2, "cooldown": 0.05, "size_min": 60, "size_max": 60, "type": "mother", "young": 3},
		{"start": 0.05, "spawns": 7, "cooldown": 0.05, "size_min": 5, "size_max": 5},
	]
	map = await _open_map("Map07", waves)
	_check(map.spawn_max == 2 * (1 + 3) + 7, "young are counted before they appear")
	await create_timer(1.0).timeout
	var crowd: Array[Node] = _mice(map)
	_check(crowd.size() == 9, "every wave mouse arrived")
	var tiny: Array[Node] = crowd.filter(func(m: Node) -> bool: return m.young_count == 0)
	for i: int in range(2):
		tiny[i].emit_signal("cheese")
		tiny[i].end()
	for m: Node in crowd:
		if is_instance_valid(m) and !m.is_queued_for_deletion():
			_kill(m)
	var left: Array[Node] = _mice(map).filter(func(m: Node) -> bool: return m.alive)
	_check(left.size() == 6, "only the young are left on the road")
	for i: int in range(left.size() - 1):
		_kill(left[i])
	await create_timer(2.3).timeout
	_check(map.state == 0, "the level goes on while one young mouse is left")
	_kill(left[left.size() - 1])
	_check(map.kill_count + map.stolen_count == map.spawn_max, "every mouse is accounted for")
	await create_timer(2.3).timeout
	_check(map.state == 1 and map.life > 0.0, "the level is won on the last mouse")
	await _finish()
