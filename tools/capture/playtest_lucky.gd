extends SceneTree

## Gameplay test harness (not shipped): Lucky Cat (`Cat10`). Checks which deaths pay extra coins and how many,
## that the extra coins do not count towards winning, her income, her lower refund and her upgrades.

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(20.0, true, false, true).timeout
	print("PLAYTEST LUCKY TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST LUCKY ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST LUCKY FAIL: ", label)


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
	print("PLAYTEST LUCKY RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _kill(mouse: Node) -> void:
	var blow: Node2D = Node2D.new()
	blow.set_script(load("res://scenes/Bullet.gd"))
	blow.damage = 99999.0
	mouse.on_hit(blow)
	blow.free()


## Returns the free cell nearest to `cat`.
func _free_cell_by(map: Node2D, cat: Node2D) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var gap: float = INF
	for x: int in range(map.max_cell_x + 1):
		for y: int in range(map.max_cell_y + 1):
			var center: Vector2 = Vector2(x, y) * 128.0 + Vector2(64.0, 64.0)
			if map.can_build(center) and center.distance_to(cat.global_position) < gap:
				gap = center.distance_to(cat.global_position)
				best = Vector2i(x, y)
	return best


## Kills a fresh mouse `distance` pixels along the road and returns how many coins the level gained.
func _coins_for_kill(map: Node2D, health: float, distance: float) -> float:
	var mouse: PathFollow2D = _spawn(map, "regular", health, distance)
	await _step_physics(2)
	var before: float = map.coins
	_kill(mouse)
	return map.coins - before


func _run() -> void:
	var quiet: Array = [{"start": 9999, "spawns": 1, "cooldown": 1.0, "size_min": 50, "size_max": 50}]
	var map: Node2D = await _open_map("Map07", quiet)
	map.total_worth = 99999.0
	var lucky: Node2D = _build(map, "Cat10", Vector2i(5, 2))
	var near: float = map.el_path.curve.get_closest_offset(map.el_path.to_local(lucky.global_position))
	var far: float = 0.0
	while map.get_road_transform(far).origin.distance_to(lucky.global_position) < lucky.aggro_range * 2.0:
		far += 20.0
	var health: float = 150.0
	var worth: float = load("res://scenes/Mouse.gd").calculate_worth(health)

	# Extra coins inside her range only, and never towards the win.
	var won: float = map.kill_worth
	var paid: float = await _coins_for_kill(map, health, near)
	_check(is_equal_approx(paid, worth * (1.0 + lucky.bonus / 100.0)), "a mouse that dies in her range pays the bonus")
	_check(is_equal_approx(map.kill_worth, won + worth), "the bonus does not count towards winning")
	_check(is_equal_approx(lucky.earned, worth * lucky.bonus / 100.0), "she counts what she earned")
	_check(is_equal_approx(await _coins_for_kill(map, health, far), worth), "a mouse that dies elsewhere pays the usual coins")

	# Swallowed mice pay it too, for the young on their back as well.
	var fat: Node2D = _build(map, "Cat3", _free_cell_by(map, lucky))
	fat.set_physics_process(false)
	var family: PathFollow2D = _spawn(map, "mother", health, near, 0, 4)
	await _step_physics(2)
	var family_worth: float = family.worth + family.get_young_worth()
	var before: float = map.coins
	fat.locked_target = family
	fat.grab_target()
	_check(family.is_grabbed() and is_equal_approx(map.coins - before, family_worth * (1.0 + lucky.bonus / 100.0)), "a swallowed family pays the bonus")

	# Two of them: the best bonus counts once.
	var second: Node2D = _build(map, "Cat10", _free_cell_by(map, lucky))
	_check(second.global_position.distance_to(map.get_road_transform(near).origin) <= second.aggro_range, "the second one reaches the same spot")
	var first_bonus: float = lucky.bonus
	second.up_bonus(20.0)
	_check(is_equal_approx(await _coins_for_kill(map, health, near), worth * (1.0 + second.bonus / 100.0)) and second.bonus > first_bonus, "with two of them only the best bonus counts")
	var spent: int = map.data["Cat10"]["cost"]
	before = map.coins
	second.on_delete_confirm()
	_check(is_equal_approx(map.coins - before, int(spent * second.refund)) and second.refund < fat.refund, "selling her gives back less than other cats do")

	# Frightened, she earns nothing.
	lucky.up_income(1)
	_check(lucky.scare(5.0, 0.0), "she can be frightened")
	_check(is_equal_approx(await _coins_for_kill(map, health, near), worth), "frightened she gives no bonus")
	before = map.coins
	lucky._income_timer = lucky.get_cooldown()
	await _step_physics(3)
	_check(is_equal_approx(map.coins, before), "frightened she has no income")
	lucky.fright_timer = 0.0

	# Income.
	await _step_physics(3)
	_check(is_equal_approx(map.coins, before + lucky.income), "her income arrives when it is due")
	before = map.coins
	lucky.up_income(1)
	lucky._income_timer = lucky.get_cooldown()
	await _step_physics(3)
	_check(is_equal_approx(map.coins, before + 2.0), "Savings adds to Piggy Bank")
	before = map.coins
	await _step_physics(10)
	_check(is_equal_approx(map.coins, before), "then she starts counting again")
	var alone: float = lucky.get_cooldown()
	var diva: Node2D = _build(map, "Cat8", _free_cell_by(map, lucky))
	_check(diva.can_cheer(lucky) and lucky.get_cooldown() < alone, "a Diva makes her income come faster")

	# Coins pop up for whole coins, not for each crumb.
	await create_timer(1.0).timeout
	var pops: Callable = func() -> int: return lucky.get_children().filter(func(n: Node) -> bool: return n is Sprite2D and n.texture == lucky.COIN_TEX).size()
	lucky._purse = 0.0
	lucky.earn(0.05)
	_check(pops.call() == 0, "a crumb of a coin shows nothing")
	lucky.earn(0.95)
	_check(pops.call() == 1, "a whole coin pops up")
	lucky.earn(50.0)
	_check(pops.call() <= 1 + lucky.MAX_POPS, "a big payment does not flood the screen")

	# Upgrades and texts.
	for action: Node in [lucky.get_node("Actions/Up1"), lucky.get_node("Actions/Up1/UpGold"), lucky.get_node("Actions/Up2"), lucky.get_node("Actions/Up2/UpSavings")]:
		_check(lucky.has_method(action.method) and action.cost > 0 and tr(action.action_name) != action.action_name and !action.description.contains("action_"), "%s is ready to buy" % action.action_name)
	var reach: float = lucky.aggro_range
	lucky.callv(lucky.get_node("Actions/Up1").method, lucky.get_node("Actions/Up1").binds)
	_check(lucky.aggro_range > reach, "Bigger Bell widens her range")
	for language: String in ["en", "pt_BR"]:
		TranslationServer.set_locale(language)
		_check(!lucky.get_stats_text().contains("%s") and lucky.get_stats_text().contains(str(int(lucky.bonus))), "her stats read well in %s" % language)
	TranslationServer.set_locale("en")
	fat.queue_free()
	map.select_cat(lucky)
	lucky.earn(3.0)
	await create_timer(0.35).timeout
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute("res://captures/new")
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://captures/new/lucky_cat.png") == OK, "screenshot saved")
	await _finish()
