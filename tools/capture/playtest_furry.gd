extends SceneTree

## Gameplay & UI test harness (not shipped): verifies Furry Cat (`Cat5` / Gata Peluda)
## translations, short-range furball entangle mechanics (regular mouse 70% move speed,
## kangaroo mouse loses hop + uses regular `walk` animation + matches entangled regular
## mouse walk speed + resumes hopping on expiry), upgrades, and the updated HUD layout
## (cog & speed moved left, 2 columns x 5 cat slots on right).

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(35.0, true, false, true).timeout
	print("PLAYTEST FURRY TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST FURRY ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST FURRY FAIL: ", label)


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


func _clear_mice(map: Node2D) -> void:
	for m: Node in get_nodes_in_group("mice"):
		if is_instance_valid(m) and m.has_method("end"):
			m.end()
	await _step_frames(2)


func _run() -> void:
	for tr_path: String in ProjectSettings.get_setting("locale/translations", []):
		var tr_res: Translation = load(tr_path) as Translation
		if tr_res != null:
			TranslationServer.add_translation(tr_res)

	# 1. Verify EN and pt_BR translations for Furry Cat / Gata Peluda.
	TranslationServer.set_locale("en")
	_check(TranslationServer.translate("cat5") == "Furry cat", "EN translation for cat5 is 'Furry cat' (got '%s')" % TranslationServer.translate("cat5"))
	_check(TranslationServer.translate("cat5_description") != "cat5_description", "EN cat5_description translated")
	TranslationServer.set_locale("pt_BR")
	_check(TranslationServer.translate("cat5") == "Gata peluda", "pt_BR translation for cat5 is 'Gata peluda' (got '%s')" % TranslationServer.translate("cat5"))
	_check(TranslationServer.translate("cat5_description") != "cat5_description", "pt_BR cat5_description translated")
	TranslationServer.set_locale("en")

	# 2. Load Map04 (clear 850px straight horizontal top corridor at y=192, t=1150..2000) and verify new HUD layout.
	var packed: PackedScene = load("res://scenes/maps/Map04.tscn") as PackedScene
	var map: Node2D = packed.instantiate() as Node2D
	# Keep a single far-future wave so Map._ready() doesn't trigger an immediate win pause.
	map.wave_list = [{"start": 9999, "spawns": 5, "cooldown": 10.0, "size_min": 50, "size_max": 50}]
	root.add_child(map)
	current_scene = map
	await _step_frames(6)

	var vp_size: Vector2 = root.get_visible_rect().size
	var settings_btn: Button = map.get_node("%SettingsButton") as Button
	var speed_btn: Button = map.get_node("%ButtonSpeed1") as Button
	var top_bar: Control = map.get_node("UI/HUD/TopBar") as Control
	var cat_cols: Control = map.get_node("UI/HUD/ActionBar/CatColumns") as Control
	var col_left: Control = map.get_node("UI/HUD/ActionBar/CatColumns/ColLeft") as Control
	var col_right: Control = map.get_node("UI/HUD/ActionBar/CatColumns/ColRight") as Control

	_check(settings_btn != null and speed_btn != null, "SettingsButton and ButtonSpeed1 found via unique names")
	var settings_rect: Rect2 = settings_btn.get_global_rect()
	var speed_rect: Rect2 = speed_btn.get_global_rect()
	var topbar_rect: Rect2 = top_bar.get_global_rect()
	_check(settings_rect.end.x < topbar_rect.position.x, "SettingsButton moved to left of TopBar (end.x=%.1f < %.1f)" % [settings_rect.end.x, topbar_rect.position.x])
	_check(speed_rect.end.x < topbar_rect.position.x, "ButtonSpeed1 moved to left of TopBar (end.x=%.1f < %.1f)" % [speed_rect.end.x, topbar_rect.position.x])
	_check(settings_rect.position.x >= 0.0 and settings_rect.position.y >= 0.0, "SettingsButton inside viewport top-left")
	_check(!settings_rect.intersects(speed_rect), "SettingsButton and ButtonSpeed1 do not overlap")

	# Speed button signal still works after moving to TopLeftBar
	map._on_ButtonSpeed1_pressed()
	_check(speed_btn.text == "2" and is_equal_approx(Engine.time_scale, 2.0), "Speed button cycles to 2x")
	map._on_ButtonSpeed1_pressed()
	map._on_ButtonSpeed1_pressed()
	_check(speed_btn.text == "1" and is_equal_approx(Engine.time_scale, 1.0), "Speed button cycles back to 1x")

	# Verify 2 columns x 5 slots structure on right side
	_check(cat_cols.get_child_count() == 2, "CatColumns has 2 columns")
	_check(col_left.get_child_count() == 5, "ColLeft has 5 cat slots")
	_check(col_right.get_child_count() == 5, "ColRight has 5 cat slots")
	var action_btns: Array[Node] = get_nodes_in_group("action_button")
	_check(action_btns.size() >= 5, "at least 5 cat action buttons registered (got %d)" % action_btns.size())
	var cat5_btn: Control = map.get_node("UI/HUD/ActionBar/CatColumns/ColRight/M6/Cat5") as Control
	var cat5_rect: Rect2 = cat5_btn.get_global_rect()
	_check(cat5_rect.end.y <= vp_size.y + 1.0 and cat5_rect.end.x <= vp_size.x + 1.0,
		"Cat5 button fits fully inside viewport (end=%.1f,%.1f <= %.1f,%.1f)" % [cat5_rect.end.x, cat5_rect.end.y, vp_size.x, vp_size.y])
	_check(!cat_cols.get_global_rect().intersects(topbar_rect), "CatColumns does not overlap TopBar")
	_check(!cat_cols.get_global_rect().intersects(settings_rect), "CatColumns does not overlap SettingsButton")

	# 3. Verify Cat5 is short-range compared to Cat1.
	# On Map04, the top straight road runs horizontally at y=192 from x=1184 (t~1110) left to x=224 (t~2070).
	# Placing Cat5 at (704, 320) puts it 128px directly below t~1590 (inside its 160px short range).
	map.add_coins(500)
	var cat1: Node2D = await _build_cat_at(map, "Cat1", Vector2(320, 320))
	var cat5: Node2D = await _build_cat_at(map, "Cat5", Vector2(704, 320))
	_check(cat1 != null and cat5 != null, "built Cat1 and Cat5 cleanly")
	_check(float(cat5.aggro_range) < float(cat1.aggro_range),
		"Furry Cat is short-range (%.1f < Cat1 %.1f)" % [float(cat5.aggro_range), float(cat1.aggro_range)])
	# Remove Cat1 so only Cat5 shoots during mechanics tests
	cat1.on_delete_confirm()
	await _step_frames(2)

	# 4. Verify regular mouse slow (~70% move speed) via real Cat5 BulletFur hit.
	var test_speed: float = 65.0
	var reg_target: PathFollow2D = _spawn_test_mouse(map, "regular", 400.0, test_speed, 1520.0)
	var reg_control: PathFollow2D = _spawn_test_mouse(map, "regular", 400.0, test_speed, 1140.0)
	# Wait for Cat5 to shoot & hit reg_target
	var hit_frames: int = 0
	while hit_frames < 180 and is_instance_valid(reg_target) and !reg_target.is_entangled():
		await physics_frame
		hit_frames += 1
	_check(is_instance_valid(reg_target) and reg_target.is_entangled(),
		"Cat5 furball entangled regular mouse (frames=%d)" % hit_frames)
	var fur_vis: Node = reg_target.get_node_or_null("Sprite2D/FurTangle")
	_check(fur_vis != null and (fur_vis as CanvasItem).visible, "FurTangle visual overlay visible on entangled regular mouse")

	# Wait for brief 0.2s gethit animation to finish so both mice walk steadily
	await _step_physics(18)
	# Keep reg_target entangled throughout our 1.0s measurement window (and delete Cat5 so it won't re-hit mid-window!)
	cat5.on_delete_confirm()
	await _step_frames(2)
	reg_target.entangle_timer = 3.0
	var reg_t0: float = reg_target.t
	var ctrl_t0: float = reg_control.t
	await _step_physics(60)
	var reg_dist: float = reg_target.t - reg_t0
	var ctrl_dist: float = reg_control.t - ctrl_t0
	var reg_ratio: float = reg_dist / maxf(ctrl_dist, 0.001)
	_check(reg_ratio >= 0.66 and reg_ratio <= 0.74,
		"entangled regular mouse moves at ~70%% speed (ratio=%.3f, entangled=%.1f vs normal=%.1f)" % [reg_ratio, reg_dist, ctrl_dist])

	await _clear_mice(map)

	# 5. Verify Kangaroo Mouse: hops faster before entangle -> loses hop, uses `walk` anim,
	# and moves at exact entangled regular speed (~70% of base walk speed) while entangled -> resumes hopping on expiry!
	cat5 = await _build_cat_at(map, "Cat5", Vector2(704, 320))
	var kang: PathFollow2D = _spawn_test_mouse(map, "kangaroo", 400.0, test_speed, 1150.0)
	var reg_ref: PathFollow2D = _spawn_test_mouse(map, "regular", 400.0, test_speed, 1150.0)
	await _step_physics(4)
	var kang_pre_t0: float = kang.t
	var ref_pre_t0: float = reg_ref.t
	await _step_physics(40)
	var kang_pre_dist: float = kang.t - kang_pre_t0
	var ref_pre_dist: float = reg_ref.t - ref_pre_t0
	_check(kang_pre_dist > ref_pre_dist * 1.4,
		"unentangled kangaroo hops faster than regular mouse (%.1f vs %.1f)" % [kang_pre_dist, ref_pre_dist])
	_check((kang.get_node("AnimationPlayer") as AnimationPlayer).assigned_animation == "kangaroo/hop",
		"unentangled kangaroo uses kangaroo/hop animation")

	# Move kangaroo into Cat5's short range so Cat5 hits it with BulletFur
	kang.t = 1540.0
	kang.progress = 1540.0
	var k_hit_frames: int = 0
	while k_hit_frames < 180 and is_instance_valid(kang) and !kang.is_entangled():
		await physics_frame
		k_hit_frames += 1
	_check(is_instance_valid(kang) and kang.is_entangled(),
		"Cat5 furball entangled kangaroo mouse (frames=%d)" % k_hit_frames)

	# Remove Cat5 so neither mouse gets re-hit (`gethit` pauses) during our clean 1.0s speed measurement
	cat5.on_delete_confirm()
	await _step_physics(18)
	kang.entangle_timer = 2.0
	reg_ref.apply_entangle(0.70, 2.0)
	var kang_anim: AnimationPlayer = kang.get_node("AnimationPlayer") as AnimationPlayer
	var kang_shadow: Sprite2D = kang.get_node("Sprite2D/SpriteShadow") as Sprite2D
	_check(kang_anim.current_animation == "walk",
		"entangled kangaroo forced into regular 'walk' animation (got '%s')" % kang_anim.current_animation)
	_check(!kang.is_airborne(), "entangled kangaroo is not airborne")
	_check(!kang_shadow.visible, "entangled kangaroo hides hop shadow")
	var k_fur_vis: Node = kang.get_node_or_null("Sprite2D/FurTangle")
	_check(k_fur_vis != null and (k_fur_vis as CanvasItem).visible, "FurTangle overlay visible on entangled kangaroo")

	var kang_ent_t0: float = kang.t
	var ref_ent_t0: float = reg_ref.t
	var kang_v0: float = kang.v_offset
	await _step_physics(60)
	var kang_ent_dist: float = kang.t - kang_ent_t0
	var ref_ent_dist: float = reg_ref.t - ref_ent_t0
	var kang_vs_ent_reg: float = kang_ent_dist / maxf(ref_ent_dist, 0.001)
	var kang_vs_base: float = kang_ent_dist / maxf(test_speed, 0.001)
	_check(kang_vs_ent_reg >= 0.95 and kang_vs_ent_reg <= 1.05,
		"entangled kangaroo matches entangled regular walk speed (ratio=%.3f, kang=%.1f vs reg_ent=%.1f)" % [kang_vs_ent_reg, kang_ent_dist, ref_ent_dist])
	_check(kang_vs_base >= 0.66 and kang_vs_base <= 0.74,
		"entangled kangaroo moves at ~70%% of base walk speed (ratio=%.3f)" % kang_vs_base)
	_check(is_equal_approx(kang.v_offset, kang_v0), "entangled kangaroo does not laterally hop (v_offset steady)")

	# Let entangle expire and verify kangaroo resumes hopping cleanly!
	kang.entangle_timer = 0.05
	await _step_physics(15)
	_check(!kang.is_entangled(), "kangaroo entangle expires cleanly")
	_check(kang_anim.assigned_animation == "kangaroo/hop",
		"kangaroo resumes kangaroo/hop after entangle expires (got '%s')" % kang_anim.assigned_animation)
	_check(kang_shadow.visible, "kangaroo shadow restored after entangle expires")
	var kang_post_t0: float = kang.t
	await _step_physics(40)
	var kang_post_dist: float = kang.t - kang_post_t0
	_check(kang_post_dist > test_speed * (40.0 / 60.0) * 1.35,
		"freed kangaroo hops faster than base walk again (dist=%.1f)" % kang_post_dist)

	await _clear_mice(map)

	# 6. Verify Cat5 upgrades (Shedding Season AoE splash, Mega Hairball stronger slow, Extra Fluff, Furious Grooming).
	var cat5_up: Node2D = await _build_cat_at(map, "Cat5", Vector2(704, 320))
	var base_range: float = float(cat5_up.aggro_range)
	var base_cd: float = float(cat5_up.cooldown)
	var base_dmg: float = float(cat5_up.damage)
	cat5_up.up_shed(20.0)
	_check(float(cat5_up.entangle_aoe_radius) > 0.0 and float(cat5_up.aggro_range) > base_range,
		"up_shed unlocks AoE fur splash and increases range")
	cat5_up.up_hairball(8.0)
	_check(float(cat5_up.entangle_speed_mult) < 0.70 and float(cat5_up.damage) > base_dmg,
		"up_hairball strengthens slow (%.2f) and boosts damage" % float(cat5_up.entangle_speed_mult))
	cat5_up.up_fluff(30.0)
	_check(float(cat5_up.cooldown) < base_cd, "up_fluff reduces cooldown")
	var cd_mid: float = float(cat5_up.cooldown)
	cat5_up.up_groom(10.0)
	_check(float(cat5_up.cooldown) < cd_mid, "up_groom further reduces cooldown")

	# 7. Visual showcase capture: Furry Cat throwing furballs at mice + entangled kangaroo + free kangaroo + full new HUD!
	cat5_up.on_delete_confirm()
	await _step_frames(2)
	var show_cat5: Node2D = await _build_cat_at(map, "Cat5", Vector2(704, 320))
	var show_cat1: Node2D = await _build_cat_at(map, "Cat1", Vector2(448, 320))
	var show_cat4: Node2D = await _build_cat_at(map, "Cat4", Vector2(960, 320))
	var show_reg: PathFollow2D = _spawn_test_mouse(map, "regular", 120.0, 55.0, 1480.0)
	var show_kang_ent: PathFollow2D = _spawn_test_mouse(map, "kangaroo", 120.0, 55.0, 1620.0)
	var show_kang_free: PathFollow2D = _spawn_test_mouse(map, "kangaroo", 120.0, 55.0, 1250.0)
	show_reg.apply_entangle(0.70, 5.0)
	show_kang_ent.apply_entangle(0.70, 5.0)
	# Let Cat5 aim and launch a visible furball mid-air!
	await _step_physics(22)
	await _step_frames(4)
	var img: Image = root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute("res://captures/new")
		var save_err: int = img.save_png("res://captures/new/furry_cat_hud.png")
		_check(save_err == OK, "saved visual showcase screenshot captures/new/furry_cat_hud.png")

	if _failures == 0:
		print("PLAYTEST FURRY PASS")
		quit(0)
	else:
		print("PLAYTEST FURRY FAILED count=%d" % _failures)
		quit(1)
