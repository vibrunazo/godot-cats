extends SceneTree

## Gameplay test harness (not shipped): Ninja Cat (`Cat7`) volleys, armor stripping, upgrades,
## and which levels offer it. Expected values come from the cat's own stats, not fixed numbers.

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(20.0, true, false, true).timeout
	print("PLAYTEST NINJA TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST NINJA ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST NINJA FAIL: ", label)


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
	print("PLAYTEST NINJA RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


## Fires one volley with nothing else going on and waits for every star to land.
func _volley(cat: Node2D) -> void:
	cat.shoot()
	await _step_physics(60)


func _run() -> void:
	var quiet: Array = [{"start": 9999, "spawns": 1, "cooldown": 1.0, "size_min": 50, "size_max": 50}]
	var earlier: Node2D = await _open_map("Map06", quiet)
	_check(!earlier.action_buttons.any(func(b: Node) -> bool: return b.name == "Cat7"), "level 6 does not offer the Ninja Cat")
	_check(earlier.action_buttons.size() == earlier.available_cats.size(), "level 6 shows exactly the cats it lists")

	var map: Node2D = await _open_map("Map07", quiet)
	var offered: Array = map.action_buttons.filter(func(b: Node) -> bool: return b.name == "Cat7")
	_check(offered.size() == 1 and offered[0].visible, "level 7 offers the Ninja Cat")
	_check(offered[0].cost == map.data["Cat7"]["cost"], "its build button shows the real cost")

	for b: Control in map.action_buttons:
		map.show_tooltip_on(b)
		await _step_physics(3)
		var tip: Rect2 = b.el_tooltip.get_global_rect()
		_check(!tip.intersects(b.get_global_rect().grow(-8.0)) and root.get_visible_rect().encloses(tip), "%s tooltip is on screen and leaves its button visible" % b.name)
		b.hide_tooltip()

	var cat: Node2D = _build(map, "Cat7", Vector2i(5, 2))
	cat.set_physics_process(false)
	var near: float = map.el_path.curve.get_closest_offset(map.el_path.to_local(cat.global_position))

	# A lone mouse takes the whole volley.
	var lone: PathFollow2D = _spawn(map, "regular", 500.0, near)
	await _step_physics(5)
	await _volley(cat)
	_check(is_equal_approx(lone.health, 500.0 - cat.star_count * cat.damage), "a lone mouse takes every star")

	# Mice share a volley, one star each.
	var pack: Array[PathFollow2D] = [lone]
	while pack.size() < cat.star_count:
		pack.append(_spawn(map, "regular", 500.0, near - 25.0 * pack.size()))
	lone.health = 500.0
	await _step_physics(5)
	await _volley(cat)
	_check(pack.all(func(m: PathFollow2D) -> bool: return is_equal_approx(m.health, 500.0 - cat.damage)), "a pack takes one star each")

	# Extra mice beyond the star count: the ones furthest along are chosen.
	var last: PathFollow2D = _spawn(map, "regular", 500.0, near - 90.0)
	await _step_physics(5)
	_check(!cat.pick_star_targets().has(last), "the mouse furthest behind is left out")

	# A mouse that dies before its star is thrown gives the star to another.
	for m: PathFollow2D in pack:
		m.end()
	await _step_physics(5)
	last.health = 500.0
	cat._throw_star(pack[0] if is_instance_valid(pack[0]) else null, 0.0)
	await _step_physics(60)
	_check(is_equal_approx(last.health, 500.0 - cat.damage), "a star for a dead mouse goes to the next one")
	last.end()

	# Armor loses one scale per star and protects health.
	var armored: PathFollow2D = _spawn(map, "regular", 200.0, near, cat.star_count + 2)
	await _step_physics(5)
	await _volley(cat)
	_check(armored.get_armor_scales() == 2 and is_equal_approx(armored.health, 200.0), "each star breaks one scale")
	armored.end()

	# A volley makes a mouse flinch but does not hold it in place.
	var runner: PathFollow2D = _spawn(map, "regular", 5000.0, near - 60.0)
	runner.speed = 60.0
	await _step_physics(5)
	var from: float = runner.t
	var frames: int = int(cat.cooldown * 60.0)
	cat.shoot()
	await _step_physics(frames)
	_check(runner.t - from > 60.0 * cat.cooldown * 0.6, "a mouse under fire keeps most of its speed")
	runner.end()

	# Upgrades, bought through the real buttons.
	for step: Array in [["star_count", 1, 1], ["star_count", 1, 1], ["damage", 2, 1], ["cooldown", 2, -1]]:
		var button: TextureButton = cat.buttons[step[1]]
		var before: float = float(cat.get(step[0]))
		var coins: float = map.coins
		var cost: int = button.action.cost
		var action_name: String = button.action.action_name
		cat.on_action_confirm(button.action, button)
		_check(signf(float(cat.get(step[0])) - before) == step[2] and is_equal_approx(map.coins, coins - cost), "%s changes %s and costs its price" % [action_name, step[0]])
	_check(cat.get_damage_text().contains(str(cat.star_count)), "stats show the number of stars")

	# Every text it shows exists in both languages.
	var keys: Array[String] = ["cat7", "cat7_description"]
	for name: String in ["star", "storm", "edge", "shadow"]:
		keys.append_array(["action_%s" % name, "action_%s_desc" % name])
	var locale: String = TranslationServer.get_locale()
	for lang: String in ["en", "pt_BR"]:
		TranslationServer.set_locale(lang)
		_check(keys.all(func(k: String) -> bool: return TranslationServer.translate(k) != k), "all texts exist in %s" % lang)
	TranslationServer.set_locale(locale)

	# A star hits one mouse, so its spark stays smaller than a mouse and does not read as splash damage.
	for m: Node in _mice(map):
		m.end()
	var struck: PathFollow2D = _spawn(map, "regular", 50.0, near)
	await _step_physics(3)
	cat.fire_bullet_at(struck)
	var widest: float = 0.0
	for i: int in range(60):
		await process_frame
		for node: Node in map.get_node("Actors").get_children():
			if node is Blast:
				var flash: Sprite2D = node.get_node("SpriteRoot/Sprite2D") as Sprite2D
				widest = maxf(widest, flash.texture.get_width() * flash.global_scale.x)
	var mouse_size: float = struck.get_node("Sprite2D/SpriteBody").get_rect().size.x * struck.global_scale.x
	_check(widest > 0.0 and widest < mouse_size, "a star leaves a spark (%d px) smaller than a small mouse (%d px)" % [widest, mouse_size])

	# Staged picture: fully upgraded volley against a mixed pack.
	for i: int in range(4):
		_spawn(map, "mother" if i % 2 == 0 else "regular", 160.0, near - 120.0 + i * 70.0, 0 if i != 1 else 5, 5 if i % 2 == 0 else 0)
	await _step_physics(5)
	cat.set_physics_process(true)
	await _step_physics(6)
	cat.shoot()
	await _step_physics(13)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://captures/new/ninja_volley.png") == OK, "screenshot saved")
	await _finish()
