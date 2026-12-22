extends SceneTree

## Gameplay test harness (not shipped): Handy Cat (`Cat9`), her mousetraps on the road and her upgrades.
## Expected values come from the cat's own stats, not fixed numbers.

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(45.0, true, false, true).timeout
	print("PLAYTEST HANDY TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST HANDY ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST HANDY FAIL: ", label)


func _step_physics(frames: int) -> void:
	for i: int in range(frames):
		await physics_frame


## Steps until `done` returns true, at most `frames` physics frames. Returns whether it did.
func _step_until(done: Callable, frames: int) -> bool:
	for i: int in range(frames):
		if done.call():
			return true
		await physics_frame
	return done.call()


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


func _build(map: Node2D, cat_name: String, cell: Vector2i) -> Node2D:
	map.add_coins(100.0)
	map.action_pressed(cat_name, null)
	map.cat_building.global_position = Vector2(cell * 128 + Vector2i(64, 64))
	map.action_released(cat_name, null)
	return map.cats_dict.get(cell) as Node2D


## Puts one mouse on the road, walking at `speed`, and returns it.
func _spawn(map: Node2D, type: String, health: float, distance: float, speed: float = 0.0, armor: int = 0) -> PathFollow2D:
	map.spawn_max = map.spawn_count + 1
	map.spawn_new_mouse(health, health, type, armor)
	var mice: Array[Node] = map.el_path.get_children().filter(func(n: Node) -> bool: return n.is_in_group("mice"))
	var mouse: PathFollow2D = mice[mice.size() - 1] as PathFollow2D
	mouse.max_health = health
	mouse.health = health
	mouse.speed = speed
	mouse.place_at(distance)
	return mouse


## Buys the next step of an upgrade through its real button and returns true if it cost its price.
func _buy(map: Node2D, cat: Node2D, slot: int) -> bool:
	map.add_coins(100.0)
	var button: TextureButton = cat.buttons[slot]
	var coins: float = map.coins
	var cost: int = button.action.cost
	cat.on_action_confirm(button.action, button)
	return is_equal_approx(map.coins, coins - cost)


## Lays one trap at `at` as if `cat` had tossed it there, and waits until it is armed.
func _lay(cat: Node2D, at: float) -> Node2D:
	cat._next_spot = at
	cat.shoot()
	var trap: Node2D = cat._traps.back() as Node2D
	await _step_until(func() -> bool: return trap.state == trap.State.WAITING, 60)
	return trap


## Clears the road of traps and stops the cat from tossing new ones.
func _idle(cat: Node2D) -> void:
	cat.max_traps = 0
	for trap: Node2D in cat._traps.duplicate():
		trap.pick_up()


func _finish() -> void:
	paused = false
	if is_instance_valid(current_scene):
		current_scene.queue_free()
		current_scene = null
	await _step_physics(3)
	print("PLAYTEST HANDY RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _run() -> void:
	var quiet: Array = [{"start": 9999, "spawns": 1, "cooldown": 1.0, "size_min": 50, "size_max": 50}]
	var earlier: Node2D = await _open_map("Map08", quiet)
	_check(!earlier.available_cats.has("Cat9") and earlier.next_map == "Map09", "level 8 does not offer her and leads to level 9")
	var map: Node2D = await _open_map("Map09", quiet)
	_check(map.action_buttons.any(func(b: Node) -> bool: return b.name == "Cat9" and b.visible and b.cost == map.data["Cat9"]["cost"]), "level 9 offers her at her real cost")

	# She fills the road on her own while it is empty, then stops.
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	var cat: Node2D = _build(map, "Cat9", Vector2i(2, 2))
	var limit: int = cat.max_traps
	var started: float = 0.0
	while cat._traps.size() < limit and started < cat.get_cooldown() * (limit + 1):
		await physics_frame
		started += 4.0 / 240.0
	_check(cat._traps.size() == limit, "she sets all %d traps with no mouse around" % limit)
	_check(started > cat.get_cooldown() * (limit - 1) - 0.1, "one per cooldown (%.1fs for %d)" % [started, limit])
	await _step_physics(int(60.0 * cat.get_cooldown() * 1.5))
	_check(cat._traps.size() == limit and map.traps.size() == limit, "then she stops at her limit")
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	var near: bool = true
	var on_road: bool = true
	var apart: bool = true
	for i: int in range(map.traps.size()):
		var trap: Node2D = map.traps[i]
		near = near and trap.global_position.distance_to(cat.global_position) <= cat.aggro_range + 1.0
		on_road = on_road and trap.global_position.distance_to(map.get_road_transform(trap.distance).origin) < 1.0
		apart = apart and (i == 0 or trap.distance - map.traps[i - 1].distance >= cat.TRAP_GAP)
	_check(near and on_road and apart, "traps lie on the road, inside her circle and apart from each other")

	# A walking mouse sets one off: damage, a stun, and she replaces it.
	cat.max_traps = 0
	var first: Node2D = map.traps[0]
	var waiting: int = cat._traps.size()
	var walker: PathFollow2D = _spawn(map, "regular", 300.0, first.distance - 60.0, 90.0)
	_check(await _step_until(func() -> bool: return first.state == first.State.SPENT, 120), "a mouse walking over a trap sets it off")
	_check(is_equal_approx(walker.health, 300.0 - cat.get_damage()), "it takes the trap's damage once")
	_check(walker.is_stunned() and is_equal_approx(walker.t, clampf(walker.t, first.distance - 40.0, first.distance)), "and is held with its nose on the trap")
	_check(cat._traps.size() == waiting - 1 and !map.traps.has(first), "the snapped trap no longer counts")
	var held: float = walker.t
	await _step_physics(int(cat.trap_stun * 60.0) - 6)
	_check(is_equal_approx(walker.t, held), "it stays held for the stun")
	await _step_physics(30)
	_check(walker.t > held, "then it walks on")
	cat.max_traps = limit
	_check(await _step_until(func() -> bool: return cat._traps.size() == limit, 90), "a rested cat replaces a trap right away")
	walker.end()
	_idle(cat)
	_check(map.traps.is_empty(), "picked up traps leave the road")

	# Who passes safely.
	var middle: float = cat._road_spots[cat._road_spots.size() / 2]
	var trap: Node2D = await _lay(cat, middle)
	var tiny: PathFollow2D = _spawn(map, "regular", trap.TOO_LIGHT, middle - 50.0, 120.0)
	await _step_until(func() -> bool: return tiny.t > middle + 30.0, 90)
	_check(tiny.t > middle and trap.state == trap.State.WAITING, "a tiny mouse is too light")
	tiny.end()
	var digger: PathFollow2D = _spawn(map, "burrow", 90.0, middle - 50.0, 100.0)
	await _step_until(func() -> bool: return digger.t > middle + 30.0, 90)
	_check(digger.t > middle and trap.state == trap.State.WAITING, "a burrowed mouse passes underneath")
	digger.place_at(middle - 50.0)
	digger.reveal(20.0)
	_check(await _step_until(func() -> bool: return trap.state == trap.State.SPENT, 180), "once dug out it is caught")
	digger.end()

	trap = await _lay(cat, middle)
	var hopper: PathFollow2D = _spawn(map, "kangaroo", 200.0, middle - 60.0, 0.0)
	hopper._hop_phase = 0.3
	map.trip_traps(hopper, middle - 60.0, middle)
	_check(hopper.is_airborne() and trap.state == trap.State.WAITING, "a kangaroo mouse clears the trap mid-hop")
	hopper.speed = 60.0
	hopper.apply_entangle(0.7, 10.0)
	_check(await _step_until(func() -> bool: return trap.state == trap.State.SPENT, 180), "grounded by fur it is caught")
	hopper.end()

	# Armor takes the hit and loses one scale.
	trap = await _lay(cat, middle)
	var armored: PathFollow2D = _spawn(map, "regular", 120.0, middle - 50.0, 90.0, 3)
	await _step_until(func() -> bool: return trap.state == trap.State.SPENT, 120)
	_check(armored.get_armor_scales() == 2 and is_equal_approx(armored.health, 120.0) and armored.is_stunned(), "armor loses one scale and still stops")
	armored.end()

	# Two mice, one trap.
	trap = await _lay(cat, middle)
	var lead: PathFollow2D = _spawn(map, "regular", 200.0, middle - 40.0, 90.0)
	var tail: PathFollow2D = _spawn(map, "regular", 200.0, middle - 55.0, 90.0)
	await _step_until(func() -> bool: return trap.state == trap.State.SPENT, 120)
	await _step_physics(40)
	_check(lead.health < 200.0 and is_equal_approx(tail.health, 200.0) and tail.t > lead.t, "only the first mouse is caught, the next one walks past")
	lead.end()
	tail.end()

	# In a fight she tosses ahead of the mice instead of behind them.
	var runner: PathFollow2D = _spawn(map, "regular", 200.0, middle, 40.0)
	await _step_physics(5)
	_check(cat.pick_spot() > runner.progress, "she picks a spot a mouse has yet to reach")
	runner.end()
	await _step_physics(5)

	# Upgrades, also on traps already waiting.
	trap = await _lay(cat, middle)
	cat.max_traps = limit
	var damage: float = cat.damage
	var cooldown: float = cat.cooldown
	_check(_buy(map, cat, 1) and cat.cooldown < cooldown and is_equal_approx(cat.get_node("Cooldown").wait_time, cat.get_cooldown()), "Assembly Line costs its price and sets them faster")
	_check(_buy(map, cat, 1) and cat.max_traps > limit, "Toolbox costs its price and allows more traps")
	_check(_buy(map, cat, 2) and cat.damage > damage and is_equal_approx(trap.damage, cat.get_damage()), "Stiff Spring strengthens waiting traps too")
	_idle(cat)
	trap = await _lay(cat, middle)
	var caught: PathFollow2D = _spawn(map, "regular", 400.0, middle - 40.0, 60.0)
	var beside: PathFollow2D = _spawn(map, "regular", 400.0, middle - 60.0)
	await _step_until(func() -> bool: return trap.state == trap.State.SPENT, 120)
	_check(is_equal_approx(beside.health, 400.0), "a plain snap spares the mouse beside it")
	caught.end()
	_check(_buy(map, cat, 2) and cat.snap_radius > 0.0, "Cheese Bait costs its price")
	trap = await _lay(cat, middle)
	beside.place_at(middle - cat.snap_radius * 0.5)
	caught = _spawn(map, "regular", 400.0, middle - 40.0, 60.0)
	var away: PathFollow2D = _spawn(map, "regular", 400.0, middle - cat.snap_radius - 60.0)
	await _step_until(func() -> bool: return trap.state == trap.State.SPENT, 120)
	_check(is_equal_approx(beside.health, 400.0 - cat.get_damage()) and is_equal_approx(away.health, 400.0), "with Cheese Bait it is hit, one further off is not")
	_check(is_equal_approx(caught.health, 400.0 - cat.get_damage()) and !beside.is_stunned(), "the caught mouse is hit once and only it is held")
	for m: PathFollow2D in [caught, beside, away]:
		m.end()

	# A Diva speeds her up, a fright stops her.
	var diva: Node2D = _build(map, "Cat8", Vector2i(3, 2))
	_check(cat.is_cheered() and cat.get_cooldown() < cat.cooldown, "a Diva speeds her up")
	await _step_until(func() -> bool: return cat.is_ready(), 300)
	_check(cat.scare(1.5, 3.0), "she can be frightened")
	cat.max_traps = limit
	await _step_physics(30)
	_check(cat._traps.is_empty(), "she sets nothing while frightened")
	_check(await _step_until(func() -> bool: return !cat._traps.is_empty(), 180), "and goes on afterwards")

	# Selling her takes the traps along.
	trap = cat._traps[0]
	map.remove_cat_at_cell(Vector2i(3, 2))
	diva.free()
	cat.on_delete_confirm()
	_check(map.traps.is_empty(), "her traps leave the road when she is sold")
	await _step_physics(40)
	_check(!is_instance_valid(cat) and !is_instance_valid(trap), "and are gone soon after")

	# Crossings are left out: a trap there would only stop one of the two directions.
	var crossing: Node2D = await _open_map("Map05", quiet)
	var length: float = crossing.el_path.curve.get_baked_length()
	var clear: bool = true
	var spots: PackedFloat32Array = crossing.get_road_spots(Vector2.ZERO, 99999.0)
	for at: float in spots:
		var point: Vector2 = crossing.get_road_transform(at).origin
		for other: int in range(0, int(length), 16):
			if absf(other - at) > 130.0 and crossing.get_road_transform(other).origin.distance_to(point) < 40.0:
				clear = false
	_check(spots.size() > 50 and clear, "no trap spots on a crossing")

	# Every text exists in both languages, and every tooltip fits.
	map = await _open_map("Map09", quiet)
	var keys: Array[String] = ["cat9", "cat9_description", "cat_stats_traps"]
	for name: String in ["toolbox", "assembly", "spring", "bait"]:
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

	# Staged picture: waiting traps, one snapping and a Ninja's star hits.
	cat = _build(map, "Cat9", Vector2i(2, 2))
	var ninja: Node2D = _build(map, "Cat7", Vector2i(3, 2))
	_check(cat.get_stats_text().contains(str(cat.max_traps)), "her stats text shows the trap limit")
	cat.max_traps = 0
	var spots9: PackedFloat32Array = cat._road_spots
	for i: int in range(5):
		await _lay(cat, spots9[int((spots9.size() - 1) * i / 4.0)])
	middle = map.traps[2].distance
	cat.up_bait()
	for i: int in range(4):
		_spawn(map, "regular", 120.0, middle - 40.0 - i * 45.0, 60.0 if i == 0 else 25.0, 3 if i == 2 else 0)
	await _step_until(func() -> bool: return map.traps.size() < 5, 120)
	await _step_physics(5)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://captures/new/handy_traps.png") == OK, "screenshot saved")
	ninja.queue_free()
	await _finish()
