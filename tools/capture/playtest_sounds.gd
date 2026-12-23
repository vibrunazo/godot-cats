extends SceneTree

## Gameplay test harness (not shipped): sound effects. Checks that the moments a player needs to notice each start
## their sound, that a crowd starts only a few of the same one, and that every player has something to play.
## Loudness is measured by `tools/sfx/check_mix.py` instead.

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(20.0, true, false, true).timeout
	print("PLAYTEST SOUNDS TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST SOUNDS ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST SOUNDS FAIL: ", label)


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
	print("PLAYTEST SOUNDS RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _kill(mouse: Node) -> void:
	var blow: Node2D = Node2D.new()
	blow.set_script(load("res://scenes/Bullet.gd"))
	blow.damage = 99999.0
	mouse.on_hit(blow)
	blow.free()


## Returns whether the player called `sound` below `owner` is playing.
func _heard(owner: Node, sound: String) -> bool:
	return (owner.get_node(sound) as AudioStreamPlayer).playing


func _hush(map: Node2D) -> void:
	for player: Node in map.find_children("Audio*", "AudioStreamPlayer", true, false):
		(player as AudioStreamPlayer).stop()


func _run() -> void:
	var quiet: Array = [{"start": 9999, "spawns": 1, "cooldown": 1.0, "size_min": 50, "size_max": 50}]
	var map: Node2D = await _open_map("Map10", quiet)
	map.total_worth = 99999.0
	map.life = 9999.0
	var game_data: Node = root.get_node("GameData")

	# Every cat and mouse has a file behind each of its players. The base scenes leave some to their variants.
	var silent: PackedStringArray = []
	for scene: PackedScene in game_data.cat_scenes + game_data.mouse_scenes.values():
		var sample: Node = scene.instantiate()
		for player: Node in sample.find_children("Audio*", "AudioStreamPlayer", true, false):
			if (player as AudioStreamPlayer).stream == null:
				silent.append("%s/%s" % [sample.name, player.name])
		sample.free()
	_check(silent.is_empty(), "no cat or mouse has an empty sound %s" % ", ".join(silent))

	# Coins and upgrades.
	var cat: Node2D = _build(map, "Cat1", Vector2i(2, 2))
	map.add_coins(100.0)
	_hush(map)
	cat.on_action_confirm(cat.el_up1_button.action, cat.el_up1_button)
	_check(_heard(map, "AudioUpgrade"), "buying an upgrade is heard")
	map.coins = 0.0
	_hush(map)
	cat.on_action_confirm(cat.el_up2_button.action, cat.el_up2_button)
	_check(!_heard(map, "AudioUpgrade"), "an upgrade that cannot be paid stays silent")
	cat.on_delete_confirm()
	_check(_heard(map, "AudioSell"), "selling a cat is heard")

	# Mice.
	var thief: PathFollow2D = _spawn(map, "regular", 60.0, 10.0)
	thief.speed = 40.0
	thief.place_at(map.el_path.curve.get_baked_length() - 2.0)
	await _step_physics(15)
	_check(_heard(map, "AudioStolen"), "stolen cheese is heard")
	var mother: PathFollow2D = _spawn(map, "mother", 100.0, 900.0, 0, 3)
	_kill(mother)
	_check(_heard(map, "AudioYoung"), "freed young are heard")
	var digger: PathFollow2D = _spawn(map, "burrow", 100.0, 900.0)
	digger.reveal(5.0)
	_check(_heard(digger, "AudioDig"), "a burrower coming up is heard")
	var victim: Node2D = _build(map, "Cat1", Vector2i(2, 2))
	var joker: PathFollow2D = _spawn(map, "prankster", 100.0, 900.0)
	joker.throw_cucumber(victim)
	_check(_heard(joker, "AudioGiggle"), "a prankster giggles as he throws")
	await create_timer(0.2).timeout
	var king: PathFollow2D = _spawn(map, "king", 500.0, 900.0)
	_check(_heard(king, "AudioCall"), "the king announces himself")
	_kill(king)
	_check(_heard(map, "AudioKingFall"), "his fall is heard")

	# Crowds.
	await create_timer(0.2).timeout
	var crowd: Array[Node] = []
	for i: int in range(12):
		crowd.append(_spawn(map, "regular", 50.0, 800.0, 1))
	for m: Node in crowd:
		_kill(m)
	var cracks: int = crowd.filter(func(m: Node) -> bool: return m._armor._audio_break.playing).size()
	for m: Node in crowd:
		_kill(m)
	var thuds: int = crowd.filter(func(m: Node) -> bool: return _heard(m, "AudioDie")).size()
	_check(crowd.all(func(m: Node) -> bool: return !m.alive), "a blast kills the whole crowd")
	_check(cracks > 0 and cracks < crowd.size() / 2 and thuds > 0 and thuds < crowd.size() / 2, "but only a few of its sounds start together")
	await create_timer(0.2).timeout
	var late: PathFollow2D = _spawn(map, "regular", 50.0, 800.0)
	_kill(late)
	_check(_heard(late, "AudioDie"), "and the next mouse is heard again")
	_check(range(AudioServer.get_bus_effect_count(0)).any(func(i: int) -> bool: return AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter and AudioServer.is_bus_effect_enabled(0, i)), "a limiter keeps the output from clipping")
	await _finish()
