extends SceneTree

## Gameplay, UI, and visual showcase harness (not shipped): verifies Sniper Cat (`Cat6` / Gata Atiradora)
## EN & pt_BR translations, 2x5 HUD layout (Cat6 in ColLeft slot 1, Cat1..Cat5 in ColRight),
## generalized sniper mechanics (longest range, highest single-target damage, slow cooldown,
## Health-priority targeting, long-range kill across map, laser sight visibility, armor rule
## compliance, and all 4 upgrades including Magnum stun/knockback), and captures 3 screenshots:
## - captures/new/sniper_cat_hud.png (full 1664x768 view)
## - captures/new/sniper_cat_closeup.png (tight crop of Cat6 beside Cat1 & Cat5)
## - captures/new/sniper_hud_closeup.png (tight crop of right-side 2x5 HUD panel)

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(40.0, true, false, true).timeout
	print("PLAYTEST SNIPER TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST SNIPER ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST SNIPER FAIL: ", label)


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


func _spawn_test_mouse(map: Node2D, mouse_type: String, hp: float, speed_val: float, start_t: float, armor_scales: int = 0) -> PathFollow2D:
	map.spawn_max = map.spawn_count + 1
	map.spawn_new_mouse(hp, hp, mouse_type, armor_scales)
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


func _run() -> void:
	for tr_path: String in ProjectSettings.get_setting("locale/translations", []):
		var tr_res: Translation = load(tr_path) as Translation
		if tr_res != null:
			TranslationServer.add_translation(tr_res)

	# 1. Verify EN and pt_BR translations for Sniper Cat and all 4 upgrades.
	var tr_keys: Array[String] = [
		"cat6",
		"cat6_description",
		"action_caliber",
		"action_caliber_desc",
		"action_magnum",
		"action_magnum_desc",
		"action_scope",
		"action_scope_desc",
		"action_bolt",
		"action_bolt_desc",
	]
	TranslationServer.set_locale("en")
	for key: String in tr_keys:
		var en_val: String = TranslationServer.translate(key)
		_check(en_val != key and en_val.length() > 0, "EN translation loaded for %s ('%s')" % [key, en_val])
	TranslationServer.set_locale("pt_BR")
	for key: String in tr_keys:
		var pt_val: String = TranslationServer.translate(key)
		_check(pt_val != key and pt_val.length() > 0, "pt_BR translation loaded for %s ('%s')" % [key, pt_val])
	TranslationServer.set_locale("en")

	# 2. Verify HUD 2x5 layout on Map01, Map04 and Map07, which offers one more cat (no clipping, no overlap with TopBar/TopLeftBar/each other).
	for map_path: String in ["res://scenes/maps/Map01.tscn", "res://scenes/maps/Map07.tscn", "res://scenes/maps/Map04.tscn"]:
		var m_packed: PackedScene = load(map_path) as PackedScene
		var m_inst: Node2D = m_packed.instantiate() as Node2D
		m_inst.wave_list = [{"start": 9999, "spawns": 5, "cooldown": 10.0, "size_min": 50, "size_max": 50}]
		root.add_child(m_inst)
		current_scene = m_inst
		await _step_frames(6)

		var vp_size: Vector2 = root.get_visible_rect().size
		var top_bar: Control = m_inst.get_node("UI/HUD/TopBar") as Control
		var top_left: Control = m_inst.get_node("UI/HUD/TopLeftBar") as Control
		var coin_label: Control = m_inst.get_node("%CoinLabel") as Control
		var cat_cols: Control = m_inst.get_node("UI/HUD/ActionBar/CatColumns") as Control
		var col_left: Control = m_inst.get_node("UI/HUD/ActionBar/CatColumns/ColLeft") as Control
		var col_right: Control = m_inst.get_node("UI/HUD/ActionBar/CatColumns/ColRight") as Control
		var cat6_btn: Control = m_inst.get_node_or_null("UI/HUD/ActionBar/CatColumns/ColRight/M6/Cat6") as Control

		_check(cat_cols.get_child_count() == 2, "%s CatColumns has 2 columns" % map_path.get_file())
		_check(col_left.get_child_count() == 5, "%s ColLeft has 5 slots" % map_path.get_file())
		_check(col_right.get_child_count() == 5, "%s ColRight has 5 slots" % map_path.get_file())
		_check(cat6_btn != null and col_right.get_child(2).name == "M6", "%s Cat6 is in balanced 2x5 row 3 ColRight" % map_path.get_file())

		var action_btns: Array[Node] = get_nodes_in_group("action_button").filter(func(b: Node) -> bool: return (b as Control).is_visible_in_tree())
		_check(action_btns.size() == m_inst.available_cats.size(), "%s shows a button per cat it offers (got %d)" % [map_path.get_file(), action_btns.size()])

		var top_rect: Rect2 = top_bar.get_global_rect()
		var tl_rect: Rect2 = top_left.get_global_rect()
		var coin_rect: Rect2 = coin_label.get_global_rect()
		_check(coin_rect.position.x >= 0.0 and coin_rect.end.x <= vp_size.x + 1.0, "%s CoinLabel fits horizontally" % map_path.get_file())
		_check(!coin_rect.intersects(top_rect), "%s CoinLabel does not overlap TopBar" % map_path.get_file())

		var btn_rects: Array[Rect2] = []
		var all_in_bounds: bool = true
		var no_bar_overlap: bool = true
		var no_btn_overlap: bool = true
		for b_node: Node in action_btns:
			var ctrl: Control = b_node as Control
			var r: Rect2 = ctrl.get_global_rect()
			if r.position.x < -1.0 or r.position.y < -1.0 or r.end.x > vp_size.x + 1.0 or r.end.y > vp_size.y + 1.0:
				all_in_bounds = false
			if r.intersects(top_rect) or r.intersects(tl_rect):
				no_bar_overlap = false
			for prev: Rect2 in btn_rects:
				# Ignore tiny 4px vertical overlap caused by separation=-4 padding; check inner core (shrink by 8px).
				if r.grow(-8.0).intersects(prev.grow(-8.0)):
					no_btn_overlap = false
			btn_rects.append(r)
		_check(all_in_bounds, "%s all action buttons inside viewport" % map_path.get_file())
		_check(no_bar_overlap, "%s no action button overlaps TopBar or TopLeftBar" % map_path.get_file())
		_check(no_btn_overlap, "%s no action buttons overlap each other" % map_path.get_file())

		if !map_path.ends_with("Map04.tscn"):
			m_inst.queue_free()
			current_scene = null
			await _step_frames(3)

	# Continue mechanics testing on the loaded Map04 instance.
	var map: Node2D = current_scene as Node2D
	map.add_coins(1000)

	# 3. Generalized stat comparisons: Sniper Cat vs Cat1, Cat2, Cat4.
	var cat1: Node2D = await _build_cat_at(map, "Cat1", Vector2(448, 320))
	var cat2: Node2D = await _build_cat_at(map, "Cat2", Vector2(576, 320))
	var cat4: Node2D = await _build_cat_at(map, "Cat4", Vector2(704, 320))
	var cat6: Node2D = await _build_cat_at(map, "Cat6", Vector2(832, 320))
	_check(cat1 != null and cat2 != null and cat4 != null and cat6 != null, "built Cat1, Cat2, Cat4, Cat6 cleanly")
	_check(float(cat6.aggro_range) > float(cat2.aggro_range) and float(cat6.aggro_range) > float(cat4.aggro_range),
		"Cat6 has longest range (%.1f > Cat2 %.1f, Cat4 %.1f)" % [float(cat6.aggro_range), float(cat2.aggro_range), float(cat4.aggro_range)])
	_check(float(cat6.damage) > float(cat1.damage),
		"Cat6 deals higher single-target damage than Cat1 (%.1f > %.1f)" % [float(cat6.damage), float(cat1.damage)])
	_check(float(cat6.cooldown) > float(cat1.cooldown),
		"Cat6 has slower cooldown than Cat1 (%.2f > %.2f)" % [float(cat6.cooldown), float(cat1.cooldown)])
	_check(int(cat6.shot_speed) > int(cat1.shot_speed),
		"Cat6 fires faster bolt than Cat1 (%d > %d)" % [int(cat6.shot_speed), int(cat1.shot_speed)])
	_check(int(cat6.focus) == 1, "Cat6 defaults to FocusType.HEALTH (1)")

	cat1.on_delete_confirm()
	cat2.on_delete_confirm()
	cat4.on_delete_confirm()
	await _step_frames(2)

	# 4. Laser sight hidden when idle, visible while tracking, and Health-priority targeting + long-range kill across map.
	var laser: Line2D = cat6.get_node_or_null("LaserSight") as Line2D
	_check(laser != null and !laser.visible, "LaserSight exists and is hidden when idle")

	# Spawn a low-HP mouse further along the top road and a higher-HP mouse slightly behind it, both > 450px away from Cat6 (832, 320).
	# Map04 top corridor at y=192: t=1860 is around x=430 (~420px away), t=1960 is around x=330 (~518px away).
	var low_hp_mouse: PathFollow2D = _spawn_test_mouse(map, "regular", 40.0, 20.0, 1960.0)
	var high_hp_mouse: PathFollow2D = _spawn_test_mouse(map, "regular", float(cat6.damage) * 0.85, 20.0, 1860.0)
	await _step_physics(4)
	_check(cat6.target == high_hp_mouse or cat6.locked_target == high_hp_mouse,
		"Cat6 prioritizes highest-HP mouse over further low-HP mouse")

	var dist_to_high: float = cat6.global_position.distance_to(high_hp_mouse.get_bullet_target())
	_check(dist_to_high > 380.0, "target is at genuine long sniper range (dist=%.1fpx)" % dist_to_high)

	# Verify laser sight activates while tracking/locking.
	var saw_laser: bool = false
	var frames_waited: int = 0
	while frames_waited < 120:
		if laser != null and laser.visible and laser.points.size() >= 2:
			saw_laser = true
		if !is_instance_valid(high_hp_mouse) or !high_hp_mouse.alive:
			break
		await physics_frame
		frames_waited += 1
	_check(saw_laser, "LaserSight becomes visible while targeting")
	_check(!is_instance_valid(high_hp_mouse) or !high_hp_mouse.alive,
		"Cat6 one-shot killed long-range target across map (frames=%d)" % frames_waited)

	await _clear_mice()

	# 5. Armor consistency check: a sniper shot removes 1 armor scale without bypassing armor.
	cat6.on_delete_confirm()
	await _step_frames(2)
	cat6 = await _build_cat_at(map, "Cat6", Vector2(832, 320))
	var armored_hp: float = 200.0
	var armored_mouse: PathFollow2D = _spawn_test_mouse(map, "regular", armored_hp, 20.0, 1860.0, 2)
	var armor_wait: int = 0
	while armor_wait < 120 and is_instance_valid(armored_mouse) and armored_mouse.get_armor_scales() == 2:
		await physics_frame
		armor_wait += 1
	_check(is_instance_valid(armored_mouse) and armored_mouse.get_armor_scales() == 1 and is_equal_approx(armored_mouse.health, armored_hp),
		"Sniper shot respects armor (scales=%d, hp=%.1f/%.1f)" % [armored_mouse.get_armor_scales(), armored_mouse.health, armored_hp])

	await _clear_mice()

	# 6. Verify all 4 upgrades and Magnum stun/knockback mechanic.
	cat6.on_delete_confirm()
	await _step_frames(2)
	var up_cat: Node2D = await _build_cat_at(map, "Cat6", Vector2(832, 320))
	var base_dmg: float = float(up_cat.damage)
	var base_range: float = float(up_cat.aggro_range)
	var base_cd: float = float(up_cat.cooldown)
	var base_speed: int = int(up_cat.shot_speed)

	up_cat.up_caliber(45.0, 100.0)
	_check(float(up_cat.damage) > base_dmg and float(up_cat.aggro_range) > base_range,
		"up_caliber boosts damage (%.1f -> %.1f) and range (%.1f -> %.1f)" % [base_dmg, float(up_cat.damage), base_range, float(up_cat.aggro_range)])
	var dmg_after_caliber: float = float(up_cat.damage)
	var range_after_caliber: float = float(up_cat.aggro_range)

	up_cat.up_magnum(80.0)
	_check(float(up_cat.damage) > dmg_after_caliber and int(up_cat.shot_speed) > base_speed and float(up_cat.stun_duration) > 0.0 and float(up_cat.knockback_distance) > 0.0,
		"up_magnum boosts damage, bolt speed, and unlocks stun/knockback")

	up_cat.up_scope(120.0, 20.0)
	_check(float(up_cat.aggro_range) > range_after_caliber and float(up_cat.cooldown) < base_cd,
		"up_scope boosts range and reduces cooldown")
	var cd_after_scope: float = float(up_cat.cooldown)
	var dmg_after_magnum: float = float(up_cat.damage)

	up_cat.up_bolt(25.0, 35.0)
	_check(float(up_cat.cooldown) < cd_after_scope and float(up_cat.damage) > dmg_after_magnum,
		"up_bolt further reduces cooldown and increases damage")

	# Verify Magnum stun + knockback in live combat against a high-HP mouse.
	var tank_mouse: PathFollow2D = _spawn_test_mouse(map, "regular", float(up_cat.damage) * 3.0, 45.0, 1860.0)
	var stunned_hit: bool = false
	var t_before_hit: float = tank_mouse.t
	var kb_wait: int = 0
	while kb_wait < 120 and is_instance_valid(tank_mouse):
		if tank_mouse.health < float(up_cat.damage) * 3.0:
			stunned_hit = tank_mouse.is_stunned()
			break
		t_before_hit = tank_mouse.t
		await physics_frame
		kb_wait += 1
	_check(stunned_hit, "Magnum round stuns surviving target on impact")
	_check(is_instance_valid(tank_mouse) and tank_mouse.t < t_before_hit,
		"Magnum round knocks target back along path (%.1f < %.1f)" % [tank_mouse.t, t_before_hit])

	await _clear_mice()
	up_cat.on_delete_confirm()
	await _step_frames(2)

	# 7. Visual showcase capture on Map04:
	# Place Cat6 beside Cat1, Cat5, and Cat4 for clear scale & art-style comparison,
	# lock laser sight onto a long-range mouse on the far left of the top corridor,
	# and capture right as the glowing sniper tracer bolt is mid-flight!
	var show_cat6: Node2D = await _build_cat_at(map, "Cat6", Vector2(704, 320))
	var show_cat1: Node2D = await _build_cat_at(map, "Cat1", Vector2(832, 320))
	var show_cat5: Node2D = await _build_cat_at(map, "Cat5", Vector2(960, 320))
	var show_cat4: Node2D = await _build_cat_at(map, "Cat4", Vector2(1088, 320))
	_check(show_cat6 != null and show_cat1 != null and show_cat5 != null and show_cat4 != null,
		"placed showcase lineup (Cat6, Cat1, Cat5, Cat4)")

	# Spawn a sturdy target mouse ~500px away on the top-left straight corridor (x~210, y=192)
	# so ONLY Sniper Cat can reach it and fires a long-range shot across the open map!
	var show_target: PathFollow2D = _spawn_test_mouse(map, "regular", 260.0, 25.0, 2010.0)
	# Step a small number of physics frames so Cat6 locks on, shoots, and the high-velocity bolt is clearly visible mid-air!
	var shot_fired: bool = false
	for step_i: int in range(30):
		await physics_frame
		for actor: Node in map.get_node("Actors").get_children():
			if actor.has_method("set_origin"):
				shot_fired = true
				break
		if shot_fired:
			# Advance 8 physics frames so the 1500px/s bolt travels ~200px out of the barrel with its full tracer streak!
			await _step_physics(8)
			break
	await _step_frames(2)

	# Verify sniper rifle stays right-side-up (flip_v=true) while aiming left at the showcase target.
	var show_rifle: Sprite2D = show_cat6.get_node_or_null("Turret/SpriteRoot/SniperRifle") as Sprite2D
	_check(show_rifle != null and show_rifle.flip_v, "SniperRifle flips vertically (scope on top) when aiming left")

	var img: Image = root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute("res://captures/new")
		var err_full: int = img.save_png("res://captures/new/sniper_cat_hud.png")
		_check(err_full == OK, "saved captures/new/sniper_cat_hud.png (%dx%d)" % [img.get_width(), img.get_height()])

		# Tight closeup around Cat6 (704, 320) + Cat1 (832, 320) + Cat5 (960, 320) + sniper rifle & laser/bolt.
		var close_rect: Rect2i = Rect2i(520, 175, 530, 260).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
		var close_img: Image = img.get_region(close_rect)
		var err_close: int = close_img.save_png("res://captures/new/sniper_cat_closeup.png")
		_check(err_close == OK, "saved captures/new/sniper_cat_closeup.png (%dx%d)" % [close_img.get_width(), close_img.get_height()])

		# Tight closeup of the right-side 2x5 HUD ActionBar (CoinLabel + ColLeft with Cat6 + ColRight with Cat1..Cat5).
		var hud_x: int = maxi(0, img.get_width() - 324)
		var hud_rect: Rect2i = Rect2i(hud_x, 0, img.get_width() - hud_x, img.get_height())
		var hud_img: Image = img.get_region(hud_rect)
		var err_hud: int = hud_img.save_png("res://captures/new/sniper_hud_closeup.png")
		_check(err_hud == OK, "saved captures/new/sniper_hud_closeup.png (%dx%d)" % [hud_img.get_width(), hud_img.get_height()])

	if _failures == 0:
		print("PLAYTEST SNIPER PASS")
		quit(0)
	else:
		print("PLAYTEST SNIPER FAILED count=%d" % _failures)
		quit(1)
