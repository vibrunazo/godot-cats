extends SceneTree

## Gameplay & visual test harness (not shipped): verifies reusable pangolin-scale
## `MouseArmor` across regular, kangaroo, and burrowing mice:
## - Any positive damage removes 1 scale before mouse health takes damage (no overflow)
## - Fat Cat (`Cat3`) melee bite eats 1 single scale (and sleeps) instead of eating the rat
## - Once scales are stripped, Fat Cat eats the unarmored rat whole as usual
## - All 6 maps load cleanly with armored waves
## - Captures a visual showcase screenshot at `captures/new/pangolin_armor.png`

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(40.0, true, false, true).timeout
	print("PLAYTEST ARMOR TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST ARMOR ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST ARMOR FAIL: ", label)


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


func _spawn_test_mouse(map: Node2D, mouse_type: String, hp: float, speed_val: float, start_t: float, armor_count: int = 0) -> PathFollow2D:
	map.spawn_max = map.spawn_count + 1
	map.spawn_new_mouse(hp, hp, mouse_type, armor_count)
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


func _clear_mice() -> void:
	for m: Node in get_nodes_in_group("mice"):
		if is_instance_valid(m) and m.has_method("end"):
			m.end()
	await _step_frames(2)


func _make_dummy_hit(dmg: float) -> Node2D:
	var n: Node2D = Node2D.new()
	n.set_meta("dummy", true)
	# Use a real Bullet script instance so `.get("damage")` works cleanly with strict typing
	var b: PackedScene = load("res://scenes/BulletBasic.tscn") as PackedScene
	var bullet: Node2D = b.instantiate() as Node2D
	bullet.damage = dmg
	n.free()
	return bullet


func _run() -> void:
	# 1. Verify Map01-Map06 load cleanly and include armored waves.
	for map_path: String in [
		"res://scenes/maps/Map01.tscn",
		"res://scenes/maps/Map02.tscn",
		"res://scenes/maps/Map03.tscn",
		"res://scenes/maps/Map04.tscn",
		"res://scenes/maps/Map05.tscn",
		"res://scenes/maps/Map06.tscn",
	]:
		var ps: PackedScene = load(map_path) as PackedScene
		var inst: Node2D = ps.instantiate() as Node2D
		var armored_waves: int = 0
		for w: Dictionary in inst.wave_list:
			if int(w.get("armor", 0)) > 0:
				armored_waves += 1
		_check(armored_waves >= 1, "%s has %d armored wave(s)" % [map_path.get_file(), armored_waves])
		inst.free()

	# 2. Load Map04 with a far-future dummy wave for deterministic testing.
	var packed: PackedScene = load("res://scenes/maps/Map04.tscn") as PackedScene
	var map: Node2D = packed.instantiate() as Node2D
	map.wave_list = [{"start": 9999, "spawns": 5, "cooldown": 10.0, "size_min": 50, "size_max": 50}]
	root.add_child(map)
	current_scene = map
	await _step_frames(6)
	map.add_coins(500)

	# 3. Core 5-scale + 100-HP rule: ANY positive damage (tiny or huge) removes 1 scale, 0 HP damage until 0 scales.
	var init_scales: int = 5
	var init_hp: float = 100.0
	var rat: PathFollow2D = _spawn_test_mouse(map, "regular", init_hp, 45.0, 1200.0, init_scales)
	await _step_frames(2)
	_check(rat.has_armor() and rat.get_armor_scales() == init_scales, "rat spawned with %d pangolin scales" % init_scales)
	var armor_node: Node = rat.get_node_or_null("Sprite2D/SpriteBody/MouseArmor")
	_check(armor_node != null, "MouseArmor mounted on SpriteBody")
	var scales_root: Node = armor_node.get_node("ScalesRoot")
	_check(scales_root.get_child_count() == init_scales, "visual pangolin scale count matches %d" % init_scales)

	# Hit 1..5 with varied damages: tiny (0.25), small (8), normal (20), huge (500), tiny (0.01)
	var test_damages: Array[float] = [0.25, 8.0, 20.0, 500.0, 0.01]
	for idx: int in range(test_damages.size()):
		var dummy: Node2D = _make_dummy_hit(test_damages[idx])
		rat.on_hit(dummy)
		dummy.free()
		await _step_frames(1)
		var expected_left: int = init_scales - (idx + 1)
		_check(rat.get_armor_scales() == expected_left and is_equal_approx(rat.health, init_hp),
			"hit #%d (dmg=%.2f) stripped 1 scale (%d left) with full %.1f HP intact" % [idx + 1, test_damages[idx], rat.get_armor_scales(), rat.health])
	_check(!rat.has_armor(), "rat armor depleted after %d hits" % init_scales)
	_check(scales_root.get_child_count() == 0, "all visual scale sprites removed after depletion")

	# Hit 6 (now unarmored!): must deal full damage to HP!
	var final_dmg: float = 27.5
	var dummy_final: Node2D = _make_dummy_hit(final_dmg)
	rat.on_hit(dummy_final)
	dummy_final.free()
	await _step_frames(1)
	_check(is_equal_approx(rat.health, init_hp - final_dmg),
		"6th hit dealt %.1f HP damage after scales depleted (hp=%.1f)" % [final_dmg, rat.health])

	await _clear_mice()

	# 4. Direct counter to Fat Cat (`Cat3`): each Fat Cat bite eats ONE single scale, NOT the rat!
	var fat_cat: Node2D = await _build_cat_at(map, "Cat3", Vector2(704, 320))
	_check(fat_cat != null, "Fat Cat (Cat3) placed cleanly")
	var armored_big: PathFollow2D = _spawn_test_mouse(map, "regular", 200.0, 35.0, 1560.0, 3)
	var wait_f: int = 0
	while wait_f < 180 and is_instance_valid(armored_big) and armored_big.get_armor_scales() == 3:
		await physics_frame
		wait_f += 1
	_check(is_instance_valid(armored_big) and armored_big.alive and armored_big.is_ready(),
		"armored rat survived Fat Cat attack (frames=%d)" % wait_f)
	_check(armored_big.get_armor_scales() == 2,
		"Fat Cat ate exactly 1 scale (remaining=%d)" % armored_big.get_armor_scales())
	_check(is_equal_approx(armored_big.health, 200.0),
		"armored rat kept full 200 HP after Fat Cat ate its scale (hp=%.1f)" % armored_big.health)
	var grab_l: Node = fat_cat.get_node("%grab_l")
	_check(grab_l.get_child_count() >= 1, "detached pangolin scale visibly grabbed in Fat Cat's paw")
	# Wait for Fat Cat eat animation to finish -> should transition into sleeping on cooldown!
	await _step_physics(70)
	var fat_anim: AnimationPlayer = fat_cat.get_node("AnimationPlayer") as AnimationPlayer
	_check(fat_anim.current_animation == "sleeping" or fat_cat.state != 1,
		"Fat Cat entered eat/sleeping cooldown after eating 1 scale (anim='%s')" % fat_anim.current_animation)

	# Now strip the remaining 2 scales (simulating fast attackers) and place a fresh Fat Cat at the end!
	armored_big.set_armor(0)
	var fat_cat_end: Node2D = await _build_cat_at(map, "Cat3", Vector2(448, 320))
	armored_big.t = 1820.0
	armored_big.progress = 1820.0
	var grab_f: int = 0
	while grab_f < 180 and is_instance_valid(armored_big) and armored_big.is_ready():
		await physics_frame
		grab_f += 1
	_check(!is_instance_valid(armored_big) or armored_big.is_grabbed() or !armored_big.alive,
		"unarmored rat eaten whole by Fat Cat at the end (frames=%d)" % grab_f)

	fat_cat.on_delete_confirm()
	fat_cat_end.on_delete_confirm()
	await _clear_mice()

	# 5. Reusability across MouseKangaroo + Furry Cat, and MouseBurrow + Detective Cat!
	var arm_kang: PathFollow2D = _spawn_test_mouse(map, "kangaroo", 120.0, 55.0, 1550.0, 3)
	var furry_cat: Node2D = await _build_cat_at(map, "Cat5", Vector2(704, 320))
	var fk_f: int = 0
	while fk_f < 180 and is_instance_valid(arm_kang) and arm_kang.get_armor_scales() == 3:
		await physics_frame
		fk_f += 1
	_check(is_instance_valid(arm_kang) and arm_kang.get_armor_scales() == 2 and is_equal_approx(arm_kang.health, 120.0),
		"Furry Cat furball stripped 1 scale from armored kangaroo without HP damage")
	_check(arm_kang.is_entangled(), "Furry Cat furball still entangled armored kangaroo's legs")
	furry_cat.on_delete_confirm()
	await _clear_mice()

	var arm_burrow: PathFollow2D = _spawn_test_mouse(map, "burrow", 120.0, 45.0, 1550.0, 3)
	var det_cat: Node2D = await _build_cat_at(map, "Cat4", Vector2(704, 320))
	var db_f: int = 0
	while db_f < 180 and is_instance_valid(arm_burrow) and arm_burrow.is_burrowed():
		await physics_frame
		db_f += 1
	_check(is_instance_valid(arm_burrow) and !arm_burrow.is_burrowed(), "Detective Cat flushed armored burrowing mouse")
	_check(arm_burrow.get_armor_scales() == 2 and is_equal_approx(arm_burrow.health, 120.0),
		"Detective flush stripped 1 scale from armored burrower while preserving 120 HP (scales=%d, hp=%.1f)" % [arm_burrow.get_armor_scales(), arm_burrow.health])
	det_cat.on_delete_confirm()
	await _clear_mice()

	# 6. Visual Showcase Capture: armored regular (8, 5, 2 scales), armored kangaroo (3), armored burrower (4),
	# plus Fat Cat eating a scale in its paw & Cat1 stripping scales!
	var show_cat1: Node2D = await _build_cat_at(map, "Cat1", Vector2(960, 320))
	var show_cat3: Node2D = await _build_cat_at(map, "Cat3", Vector2(576, 320))
	var s_reg8: PathFollow2D = _spawn_test_mouse(map, "regular", 240.0, 0.0, 1300.0, 8)
	var s_reg5: PathFollow2D = _spawn_test_mouse(map, "regular", 150.0, 0.0, 1460.0, 5)
	var s_kang3: PathFollow2D = _spawn_test_mouse(map, "kangaroo", 100.0, 0.0, 1610.0, 3)
	var s_bur4: PathFollow2D = _spawn_test_mouse(map, "burrow", 140.0, 0.0, 1760.0, 4)
	s_bur4.reveal(10.0, true)
	var s_reg2: PathFollow2D = _spawn_test_mouse(map, "regular", 150.0, 0.0, 1910.0, 2)
	await _step_physics(12)
	# Trigger one flying scale pop on s_reg5 and let show_cat3 grab a scale off s_kang3!
	var show_hit: Node2D = _make_dummy_hit(10.0)
	s_reg5.on_hit(show_hit)
	show_hit.free()
	await _step_physics(6)
	await _step_frames(4)

	var img: Image = root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute("res://captures/new")
		var save_err: int = img.save_png("res://captures/new/pangolin_armor.png")
		_check(save_err == OK, "saved visual showcase captures/new/pangolin_armor.png")
		# Also save a tight 2x-readable zoomed crop around the armored rat lineup!
		var crop_rect: Rect2i = Rect2i(260, 100, 840, 320)
		var cropped: Image = img.get_region(crop_rect)
		cropped.save_png("res://captures/new/pangolin_armor_closeup.png")

	if _failures == 0:
		print("PLAYTEST ARMOR PASS")
		quit(0)
	else:
		print("PLAYTEST ARMOR FAILED count=%d" % _failures)
		quit(1)
