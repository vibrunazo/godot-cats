extends SceneTree

## Gameplay test harness (not shipped): Rat King (`MouseKing`), the boss. Checks what he shrugs off, when he calls
## his guards, that a Fat Cat bites him instead of swallowing him, and that every guard is accounted for.

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(20.0, true, false, true).timeout
	print("PLAYTEST KING TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST KING ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST KING FAIL: ", label)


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
	print("PLAYTEST KING RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)


func _kill(mouse: Node) -> void:
	var blow: Node2D = Node2D.new()
	blow.set_script(load("res://scenes/Bullet.gd"))
	blow.damage = 99999.0
	mouse.on_hit(blow)
	blow.free()


## Hits `mouse` for `amount` damage.
func _hurt(mouse: Node, amount: float) -> void:
	var blow: Node2D = Node2D.new()
	blow.set_script(load("res://scenes/Bullet.gd"))
	blow.damage = amount
	mouse.on_hit(blow)
	blow.free()


func _guards(map: Node2D, king: Node) -> Array[Node]:
	return _mice(map).filter(func(m: Node) -> bool: return m != king and m.alive)


func _run() -> void:
	var quiet: Array = [{"start": 9999, "spawns": 1, "cooldown": 1.0, "size_min": 50, "size_max": 50}]
	var map: Node2D = await _open_map("Map10", quiet)
	map.total_worth = 99999.0

	# What he shrugs off.
	map.spawn_max = map.spawn_count + 2
	map.spawn_new_mouse(1000.0, 1000.0, "king", 2)
	map.spawn_new_mouse(1000.0, 1000.0, "king", 2)
	var twins: Array[Node] = _mice(map)
	_check(is_equal_approx(twins[0].speed, twins[1].speed) and twins[0].speed > 0.0, "he walks at the same speed every time")
	twins[1].end()
	var king: PathFollow2D = twins[0] as PathFollow2D
	king.place_at(900.0)
	var full: float = king.health
	_hurt(king, 100.0)
	_check(is_equal_approx(king.health, full) and king.get_armor_scales() == 1, "his scales take the first hits")
	_hurt(king, 100.0)
	king.apply_stun(3.0)
	_check(!king.is_stunned(), "he cannot be stunned")
	var at: float = king.t
	king.push_back(50.0)
	_check(is_equal_approx(king.t, at), "he cannot be knocked back")
	king.apply_entangle(0.5, 0.2)
	_check(is_equal_approx(king.get_move_speed_mult(), 0.75), "fur slows him half as much")
	king.clear_entangle()
	at = king.t
	var frames: int = 40
	for i: int in range(frames):
		_hurt(king, 1.0)
		await physics_frame
	_check(king.t - at > king.speed * frames / Engine.physics_ticks_per_second * 0.9, "hits do not stop him")
	var size: float = king.scale.x
	_hurt(king, king.health * 0.1)
	_check(king.scale.x < size, "he shrinks as he is hurt")
	king.end()
	await _step_physics(2)

	# Guards.
	var carried: int = root.get_node("GameData").get_mouse_young("king")
	king = _spawn(map, "king", 1000.0, 900.0, 0, carried)
	king.speed = 20.0
	map.spawn_max += carried
	_hurt(king, 200.0)
	_check(_guards(map, king).is_empty(), "he fights alone at first")
	_hurt(king, 60.0)
	var guards: Array[Node] = _guards(map, king)
	_check(guards.size() == king.guards_per_call and king.young_count == carried - guards.size(), "he calls guards once he is hurt enough")
	_check(guards.all(func(g: Node) -> bool: return g.t <= king.t and g.speed > king.speed), "they come from behind him and overtake him")
	_hurt(king, 1.0)
	_check(_guards(map, king).size() == guards.size(), "each call happens once")
	_hurt(king, king.health - 240.0)
	_check(_guards(map, king).size() == king.guards_per_call * 3, "a mighty blow past two marks brings both calls")
	for g: Node in _guards(map, king):
		_kill(g)
	var coins: float = map.coins
	_kill(king)
	_check(is_equal_approx(map.coins, coins + king.worth + king.young_count * 0.2), "he pays when he falls")
	king = _spawn(map, "king", 1000.0, 900.0, 0, carried)
	map.spawn_max += carried
	_kill(king)
	_check(_guards(map, king).size() == carried, "guards he never called scatter when he falls")
	for g: Node in _guards(map, king):
		_kill(g)

	# A Fat Cat peels him first and then bites.
	var cat: Node2D = _build(map, "Cat3", Vector2i(2, 2))
	cat.set_physics_process(false)
	var near: float = map.el_path.curve.get_closest_offset(map.el_path.to_local(cat.global_position))
	king = _spawn(map, "king", 5000.0, near, 1, 0)
	await _step_physics(5)
	cat.locked_target = king
	cat.grab_target()
	_check(king.get_armor_scales() == 0 and is_equal_approx(king.health, 5000.0), "a Fat Cat takes his last scale")
	cat.on_eat_finished()
	cat.grab_target()
	_check(king.is_ready() and king.get_parent() == map.el_path and is_equal_approx(king.health, 5000.0 - cat.get_damage()), "then bites him, since he is too big to swallow")
	king.end()

	# Everyone counts at the cheese and for the win.
	king = _spawn(map, "king", 1000.0, 10.0, 0, 3)
	var life: float = map.life
	var own_worth: float = king.worth
	var toll: float = own_worth + king.get_young_worth()
	king.speed = 40.0
	king.place_at(map.el_path.curve.get_baked_length() - 2.0)
	await _step_physics(20)
	_check(is_equal_approx(map.life, life - toll) and toll > own_worth, "he and the guards he never called steal cheese")
	map = await _open_map("Map10", [{"start": 0.05, "spawns": 1, "cooldown": 0.05, "size_min": 1000, "size_max": 1000, "type": "king", "armor": 2}])
	_check(map.spawn_max == 1 + carried, "his guards are counted before they appear")
	await create_timer(0.5).timeout
	king = _mice(map)[0] as PathFollow2D
	king.place_at(1500.0)
	for i: int in range(2):
		_hurt(king, 1.0)
	_hurt(king, king.max_health * 0.55)
	await create_timer(0.7).timeout
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute("res://captures/new")
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://captures/new/rat_king.png") == OK, "screenshot saved")
	_kill(king)
	for i: int in range(3):
		for g: Node in _guards(map, king):
			_kill(g)
	_check(map.kill_count == map.spawn_max, "every guard is accounted for")
	await create_timer(2.3).timeout
	_check(map.state == 1 and map.life > 0.0, "the level is won on the last one")
	await _finish()

