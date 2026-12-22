extends SceneTree

## Gameplay test harness (not shipped): Diva Cat (`Cat8`) cheering, stacking, upgrades and High Note.
## Expected values come from the cats' own stats, not fixed numbers.

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(20.0, true, false, true).timeout
	print("PLAYTEST DIVA TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST DIVA ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST DIVA FAIL: ", label)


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
	print("PLAYTEST DIVA RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


## Buys the next step of an upgrade through its real button and returns true if it cost its price.
func _buy(map: Node2D, cat: Node2D, slot: int) -> bool:
	map.add_coins(100.0)
	var button: TextureButton = cat.buttons[slot]
	var coins: float = map.coins
	var cost: int = button.action.cost
	cat.on_action_confirm(button.action, button)
	return is_equal_approx(map.coins, coins - cost)


func _run() -> void:
	var quiet: Array = [{"start": 9999, "spawns": 1, "cooldown": 1.0, "size_min": 50, "size_max": 50}]
	var earlier: Node2D = await _open_map("Map07", quiet)
	_check(!earlier.available_cats.has("Cat8"), "level 7 does not offer the Diva")
	var map: Node2D = await _open_map("Map08", quiet)
	_check(map.action_buttons.any(func(b: Node) -> bool: return b.name == "Cat8" and b.visible and b.cost == map.data["Cat8"]["cost"]), "level 8 offers the Diva at her real cost")

	var side: Node2D = _build(map, "Cat1", Vector2i(4, 2))
	var two_away: Node2D = _build(map, "Cat1", Vector2i(6, 2))
	var far: Node2D = _build(map, "Cat1", Vector2i(7, 2))
	var base_cooldown: float = side.cooldown
	var base_damage: float = side.damage
	_check(!side.is_cheered(), "nobody is cheered without a Diva")
	var diva: Node2D = _build(map, "Cat8", Vector2i(4, 4))
	_check(!side.is_cheered(), "a cat two rows away is not cheered yet")
	map.remove_cat_at_cell(Vector2i(4, 4))
	diva.free()
	diva = _build(map, "Cat8", Vector2i(5, 2))
	map.remove_cat_at_cell(Vector2i(6, 2))
	two_away.free()
	_check(side.is_cheered() and !far.is_cheered(), "a neighbor is cheered, a cat two cells away is not")
	_check(is_equal_approx(side.get_cooldown(), base_cooldown * (1.0 - diva.cheer_cooldown / 100.0)), "the neighbor attacks faster by the cheer")
	_check(is_equal_approx(side.get_node("Cooldown").wait_time, side.get_cooldown()), "its timer follows")
	_check(is_equal_approx(side.cooldown, base_cooldown) and is_equal_approx(side.damage, base_damage), "its own stats stay untouched")
	_check(!diva.is_cheered(), "she does not cheer herself")

	# Encore reaches further, and an upgrade bought on a cheered cat still counts in full.
	_check(await _buy(map, diva, 1) and far.is_cheered(), "Encore costs its price and reaches two cells away")
	side.up_cooldown(50.0)
	_check(is_equal_approx(side.get_node("Cooldown").wait_time, base_cooldown * 0.5 * (1.0 - diva.cheer_cooldown / 100.0)), "upgrades and cheer multiply")

	# Two Divas on the same cat count once.
	var single: float = side.get_cooldown()
	var second: Node2D = _build(map, "Cat8", Vector2i(3, 2))
	_check(is_equal_approx(side.get_cooldown(), single), "two Divas do not stack")
	map.remove_cat_at_cell(Vector2i(3, 2))
	second.free()

	# Standing Ovation reaches the bullets.
	_buy(map, diva, 1)
	_check(is_equal_approx(side.get_damage(), base_damage * (1.0 + diva.cheer_damage / 100.0)) and diva.cheer_damage > 0.0, "Standing Ovation raises neighbor damage")
	var near: float = map.el_path.curve.get_closest_offset(map.el_path.to_local(side.global_position))
	var lone: PathFollow2D = _spawn(map, "regular", 500.0, near)
	await _step_physics(5)
	side.fire_bullet_at(lone)
	await _step_physics(60)
	_check(is_equal_approx(lone.health, 500.0 - side.get_damage()), "a cheered cat's shot lands with the extra damage")
	_check(side.get_stats_text().contains(side.get_damage_text()), "its stats text shows the raised damage")

	# She never attacks.
	lone.health = 500.0
	await _step_physics(120)
	_check(diva.target == null and is_equal_approx(lone.health, 500.0), "the Diva does not attack")

	# High Note.
	lone.speed = 60.0
	lone.place_at(near)
	await _step_physics(5)
	_check(!lone.is_stunned(), "no song before the upgrade")
	lone.speed = 0.0
	var armored: PathFollow2D = _spawn(map, "regular", 200.0, near, 3)
	var away: PathFollow2D = _spawn(map, "regular", 200.0, map.el_path.curve.get_baked_length() * 0.55)
	await _step_physics(5)
	_check(_buy(map, diva, 2) and diva.note_freeze > 0.0, "High Note costs its price")
	await _step_physics(3)
	_check(armored.is_stunned() and lone.is_stunned() and !away.is_stunned(), "the note freezes mice in range only")
	armored.speed = 60.0
	var from: float = armored.t
	await _step_physics(int(diva.note_freeze * 60.0) - 10)
	_check(is_equal_approx(armored.t, from), "a frozen mouse stays put")
	await _step_physics(40)
	_check(armored.t > from, "then it walks on")
	armored.speed = 0.0
	_check(armored.get_armor_scales() == 3, "the plain note leaves armor alone")
	var wait: float = diva._note_timer
	_check(wait > 0.0 and wait <= diva.get_cooldown(), "she rests between notes")
	_buy(map, diva, 2)
	armored.place_at(near)
	await _step_physics(5)
	diva.sing()
	_check(armored.get_armor_scales() == 3 - diva.note_scales and diva.note_scales > 0, "Shattering Note breaks scales")
	_check(is_equal_approx(armored.health, 200.0), "and leaves health alone")

	# A frightened Diva falls silent.
	_check(diva.scare(1.0, 2.0) and !side.is_cheered(), "a frightened Diva cheers nobody")
	await _step_physics(75)
	_check(!diva.is_scared() and side.is_cheered(), "she starts again afterwards")

	# Selling her ends the bonus.
	diva.on_delete_confirm()
	await _step_physics(3)
	_check(!side.is_cheered() and is_equal_approx(side.get_damage(), side.damage), "selling her ends the bonus")

	# Every text exists in both languages.
	var keys: Array[String] = ["cat8", "cat8_description", "cat_stats_cheer"]
	for name: String in ["encore", "ovation", "note", "shatter"]:
		keys.append_array(["action_%s" % name, "action_%s_desc" % name])
	var locale: String = TranslationServer.get_locale()
	for lang: String in ["en", "pt_BR"]:
		TranslationServer.set_locale(lang)
		_check(keys.all(func(k: String) -> bool: return TranslationServer.translate(k) != k), "all texts exist in %s" % lang)
	TranslationServer.set_locale(locale)
	for b: Control in map.action_buttons:
		map.show_tooltip_on(b)
		await _step_physics(3)
		var tip: Rect2 = b.el_tooltip.get_global_rect()
		_check(!tip.intersects(b.get_global_rect().grow(-8.0)) and root.get_visible_rect().encloses(tip), "%s tooltip is on screen and leaves its button visible" % b.name)
		b.hide_tooltip()

	# Staged picture: a song over a crowd, with cheered neighbors.
	for m: Node in _mice(map):
		m.end()
	diva = _build(map, "Cat8", Vector2i(5, 2))
	_build(map, "Cat2", Vector2i(6, 2))
	diva.up_high_note()
	for i: int in range(5):
		_spawn(map, "regular", 90.0, near - 130.0 + i * 85.0, 4 if i % 2 == 0 else 0)
	await _step_physics(12)
	diva.sing()
	await _step_physics(16)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://captures/new/diva_song.png") == OK, "screenshot saved")
	await _finish()
