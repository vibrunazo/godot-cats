extends SceneTree

## Gameplay test harness (not shipped): verifies Hopping Kangaroo Mouse (`MouseKangaroo`)
## speed advantage, rhythmic hop arc + shadow lift, alternating lateral weave, combat/kill/grab,
## and saves a visual comparison screenshot.
## Uses native base types (`Node2D`, `PathFollow2D`) in `-s` signatures so autoloads load first.

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(35.0, true, false, true).timeout
	print("PLAYTEST KANGAROO TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST KANGAROO ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST KANGAROO FAIL: ", label)


func _step_frames(frames: int) -> void:
	for i: int in range(frames):
		await process_frame


func _step_physics(frames: int) -> void:
	for i: int in range(frames):
		await physics_frame


func _build_cat_at(map: Node, cat_name: String, pos: Vector2) -> Node2D:
	map.action_pressed(cat_name, null)
	await _step_frames(2)
	if map.cat_building == null:
		_check(false, "no cat_building for " + cat_name)
		return null
	if !map.can_build(pos):
		_check(false, "cannot build %s at %s" % [cat_name, pos])
		map.cancel_build()
		return null
	map.cat_building.global_position = pos
	map.action_released(cat_name, null)
	await _step_frames(2)
	return map.get_cat_at(pos) as Node2D


func _spawn_test_mouse(map: Node2D, mouse_type: String, hp: float, speed_val: float, start_t: float) -> PathFollow2D:
	map.spawn_max = map.spawn_count + 1
	map.spawn_new_mouse(hp, hp, mouse_type)
	map.spawn_max = map.spawn_count
	var children: Array[Node] = map.el_path.get_children()
	var spawned: PathFollow2D = null
	for i: int in range(children.size() - 1, -1, -1):
		var child: Node = children[i]
		if child.is_in_group("mice"):
			spawned = child as PathFollow2D
			break
	if spawned != null:
		spawned.max_health = hp
		spawned.health = hp
		spawned.speed = speed_val
		spawned.t = start_t
		spawned.progress = start_t
		spawned.update_scale()
	return spawned


func _run() -> void:
	for tr_path: String in ProjectSettings.get_setting("locale/translations", []):
		var tr_res: Translation = load(tr_path) as Translation
		if tr_res != null:
			TranslationServer.add_translation(tr_res)

	# 1. Deterministic mechanics tests on Map01.
	var packed: PackedScene = load("res://scenes/maps/Map01.tscn") as PackedScene
	var map: Node2D = packed.instantiate() as Node2D
	root.add_child(map)
	current_scene = map
	await _step_frames(15)
	map.add_coins(500)
	map.total_worth = 9999.0

	# Test A: Speed, AnimationPlayer hop arc lift, forward-to-back leg scaling (zero rotation), shadow, and lateral weave.
	var reg: PathFollow2D = _spawn_test_mouse(map, "regular", 80.0, 55.0, 260.0)
	var roo: PathFollow2D = _spawn_test_mouse(map, "kangaroo", 80.0, 55.0, 260.0)
	_check(roo != null and roo.has_method("get_hop_arc"), "MouseKangaroo instantiated cleanly")
	_check(roo.el_anim != null and roo.el_anim.has_animation("kangaroo/hop") and roo.el_anim.has_animation("gethit") and roo.el_anim.has_animation("dying") and roo.el_anim.has_animation("grabbed"), "existing AnimationPlayer contains kangaroo/hop alongside base animations")
	_check(roo.get_node_or_null("HopAnimationPlayer") == null, "no duplicate HopAnimationPlayer node exists")

	var max_arc: float = 0.0
	var saw_grounded: bool = false
	var min_shadow_scale: float = 10.0
	var max_body_lift: float = 0.0
	var min_leg_sx: float = 10.0
	var max_leg_sx: float = -10.0
	var min_tail_y: float = 999.0
	var max_tail_y: float = -999.0
	var legs_unrotated: bool = true
	var legs_symmetric: bool = true
	var min_v: float = 999.0
	var max_v: float = -999.0
	var base_body_pos: Vector2 = roo._base_body_pos

	for _tick: int in range(90):
		await physics_frame
		if !is_instance_valid(roo) or !roo.alive:
			break
		var arc: float = roo.get_hop_arc()
		max_arc = maxf(max_arc, arc)
		if arc <= 0.001:
			saw_grounded = true
		min_shadow_scale = minf(min_shadow_scale, roo.el_shadow.scale.x)
		max_body_lift = maxf(max_body_lift, roo.el_body.position.distance_to(base_body_pos))
		min_leg_sx = minf(min_leg_sx, roo.el_leg_top.scale.x)
		max_leg_sx = maxf(max_leg_sx, roo.el_leg_top.scale.x)
		var tip_y: float = roo.get_tail_tip_deflection()
		min_tail_y = minf(min_tail_y, tip_y)
		max_tail_y = maxf(max_tail_y, tip_y)
		if absf(roo.el_leg_top.rotation) > 0.001 or absf(roo.el_leg_bot.rotation) > 0.001:
			legs_unrotated = false
		if absf(roo.el_leg_top.scale.x - roo.el_leg_bot.scale.x) > 0.01:
			legs_symmetric = false
		min_v = minf(min_v, roo.v_offset)
		max_v = maxf(max_v, roo.v_offset)

	var reg_dist: float = reg.progress - 260.0
	var roo_dist: float = roo.progress - 260.0
	print("PLAYTEST KANGAROO info: reg_dist=%.1f roo_dist=%.1f max_arc=%.2f lift=%.1f leg_sx=[%.2f..%.2f] tail_y=[%.1f..%.1f] v_spread=%.1f" % [
		reg_dist, roo_dist, max_arc, max_body_lift, min_leg_sx, max_leg_sx, min_tail_y, max_tail_y, max_v - min_v
	])
	_check(roo_dist > reg_dist * 1.5, "kangaroo mouse travels significantly faster than regular mouse")
	_check(max_arc > 0.7 and saw_grounded, "kangaroo mouse completes airborne and grounded hop phases")
	_check(max_body_lift > 10.0 and min_shadow_scale < 0.85, "airborne hop lifts body above shrinking ground shadow")
	_check(max_leg_sx > 0.8 and min_leg_sx < -0.8 and legs_unrotated and legs_symmetric, "hind legs scale cleanly front-to-back without rotation")
	_check((max_tail_y - min_tail_y) > 8.0, "segmented tail waves significantly side-to-side while hopping")
	_check((max_v - min_v) > 8.0, "kangaroo mouse hops laterally across the road")

	if is_instance_valid(reg):
		reg.end()
	if is_instance_valid(roo):
		roo.end()
	await _step_frames(4)

	# Test B: Cats can target, damage, and kill kangaroo mice, and Fat Cat grab resets hop visuals.
	var c1: Node2D = await _build_cat_at(map, "Cat1", Vector2(448, 320))
	var roo_target: PathFollow2D = _spawn_test_mouse(map, "kangaroo", 30.0, 40.0, 380.0)
	var kills_before: int = map.kill_count
	var coins_before: float = map.coins
	Engine.time_scale = 3.0
	for _f: int in range(120):
		await process_frame
		if !is_instance_valid(roo_target) or !roo_target.alive:
			break
	Engine.time_scale = 1.0
	_check(map.kill_count > kills_before and map.coins > coins_before, "Cat1 damages and kills kangaroo mouse for coins")
	c1.on_delete_confirm()
	await _step_frames(4)

	var roo_grab: PathFollow2D = _spawn_test_mouse(map, "kangaroo", 120.0, 50.0, 420.0)
	roo_grab._hop_phase = 0.40  # mid-air peak
	roo_grab._apply_hop_visuals()
	roo_grab.on_get_grabbed(map)
	_check(!roo_grab.el_shadow.visible and roo_grab.el_body.position.is_equal_approx(roo_grab._base_body_pos) and is_equal_approx(roo_grab.el_leg_top.scale.x, 1.0), "grabbed kangaroo mouse hides shadow and resets lift and legs")
	roo_grab.end()
	await _step_frames(4)

	# Test C: A hurt mouse flashes and then looks like before, whichever animation it moves with.
	var hurt: Dictionary = {}
	for kind: String in root.get_node("GameData").mouse_scenes:
		hurt[kind] = _spawn_test_mouse(map, kind, 300.0, 40.0, 300.0)
		hurt[kind].reveal(20.0)
	await create_timer(0.5).timeout
	var bullet: Node2D = (load("res://scenes/Bullet.tscn") as PackedScene).instantiate() as Node2D
	bullet.damage = 5.0
	for kind: String in hurt:
		hurt[kind].on_hit(bullet)
	await _step_frames(2)
	var flashed: Array = hurt.keys().filter(func(kind: String) -> bool: return hurt[kind].get_node("Sprite2D").modulate.g < 0.9)
	await create_timer(0.6).timeout
	for kind: String in hurt:
		var sprite: Node2D = hurt[kind].get_node("Sprite2D")
		_check(hurt[kind].alive and kind in flashed and sprite.modulate.is_equal_approx(Color.WHITE), "%s mouse flashes when hurt and gets its color back" % kind)
		if kind == "kangaroo":
			_check(sprite.scale.is_equal_approx(Vector2.ONE), "and the kangaroo mouse its shape")
		hurt[kind].end()
	bullet.free()
	await _step_frames(4)

	# 2. Visual showcase screenshot: 3 kangaroo mice (crouch, push-off tuck, full backward-stretch apex) + 1 regular mouse.
	var show_reg: PathFollow2D = _spawn_test_mouse(map, "regular", 60.0, 0.0, 340.0)
	var show_roo_ground: PathFollow2D = _spawn_test_mouse(map, "kangaroo", 50.0, 0.0, 480.0)
	var show_roo_tuck: PathFollow2D = _spawn_test_mouse(map, "kangaroo", 50.0, 0.0, 620.0)
	var show_roo_apex: PathFollow2D = _spawn_test_mouse(map, "kangaroo", 50.0, 0.0, 760.0)
	show_roo_ground.v_offset = -10.0
	show_roo_ground._hop_phase = 0.89   # grounded crouch (legs forward beside ears)
	show_roo_ground._tail_wave_time = 0.5
	show_roo_ground._apply_hop_visuals()
	show_roo_ground._update_tail_mesh(0.0, false)
	show_roo_tuck.v_offset = 12.0
	show_roo_tuck._hop_phase = 0.125    # launch tuck (legs foreshortened under torso)
	show_roo_tuck._tail_wave_time = 2.4
	show_roo_tuck._apply_hop_visuals()
	show_roo_tuck._update_tail_mesh(0.0, false)
	show_roo_apex.v_offset = -12.0
	show_roo_apex._hop_phase = 0.40     # full mid-air apex (legs stretched straight back)
	show_roo_apex._tail_wave_time = 4.3
	show_roo_apex._apply_hop_visuals()
	show_roo_apex._update_tail_mesh(0.0, false)
	show_roo_ground.el_landing_dust.restart()
	await _step_frames(4)

	var tex: ViewportTexture = root.get_texture()
	if tex != null:
		var img: Image = tex.get_image()
		if img != null:
			var err: Error = img.save_png("res://captures/new/kangaroo_hop.png")
			_check(err == OK, "kangaroo_hop screenshot saved")

	for m_clean: PathFollow2D in [show_reg, show_roo_ground, show_roo_tuck, show_roo_apex]:
		if is_instance_valid(m_clean):
			m_clean.end()
	if is_instance_valid(current_scene):
		paused = false
		current_scene.queue_free()
		current_scene = null
	await _step_frames(3)
	if _failures > 0:
		print("PLAYTEST KANGAROO RESULT: FAIL (", _failures, ")")
		quit(1)
		return
	print("PLAYTEST KANGAROO RESULT: PASS")
	quit(0)
