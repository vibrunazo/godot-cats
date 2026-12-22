extends SceneTree

## Gameplay test harness (not shipped): verifies Burrowing Rodent (`MouseBurrow`)
## and Detective Cat (`Cat4`) mechanics, upgrades, Map04-06 burrowing waves,
## localization keys, and saves a mid-combat visual screenshot.
## Note: Uses native base types (`Node2D`, `PathFollow2D`) in `-s` script signatures
## so `Cat.gd`/`Mouse.gd` are loaded after autoloads (`Global`, `GameData`).

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(35.0, true, false, true).timeout
	print("PLAYTEST BURROW TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST BURROW ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST BURROW FAIL: ", label)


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
	# Keep spawn_max pinned to spawn_count so built-in Map01 wave timers cannot inject extra mice.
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

	# 1. Localization check (EN and pt_BR).
	TranslationServer.set_locale("en")
	_check(TranslationServer.translate("cat4") != "cat4", "en translation loaded for cat4")
	_check(TranslationServer.translate("action_monocle") != "action_monocle", "en translation loaded for action_monocle")
	TranslationServer.set_locale("pt_BR")
	_check(TranslationServer.translate("cat4") != "cat4", "pt_BR translation loaded for cat4")
	TranslationServer.set_locale("en")

	# 2. Verify Map01 through Map06 instantiate cleanly and contain burrowing waves.
	for map_path: String in [
		"res://scenes/maps/Map01.tscn",
		"res://scenes/maps/Map02.tscn",
		"res://scenes/maps/Map03.tscn",
		"res://scenes/maps/Map04.tscn",
		"res://scenes/maps/Map05.tscn",
		"res://scenes/maps/Map06.tscn",
	]:
		var m_packed: PackedScene = load(map_path) as PackedScene
		var m_inst: Node2D = m_packed.instantiate() as Node2D
		root.add_child(m_inst)
		await _step_frames(3)
		var has_burrow: bool = false
		for w: Dictionary in m_inst.wave_list:
			if str(w.get("type", "regular")) == "burrow":
				has_burrow = true
				break
		_check(has_burrow and m_inst.spawn_max > 0 and m_inst.total_worth > 0.0, "%s has valid burrow waves" % map_path)
		m_inst.queue_free()
		await _step_frames(2)

	# 3. Deterministic mechanics tests on Map01.
	var packed: PackedScene = load("res://scenes/maps/Map01.tscn") as PackedScene
	var map: Node2D = packed.instantiate() as Node2D
	root.add_child(map)
	current_scene = map
	await _step_frames(15)
	map.add_coins(1000)
	map.total_worth = 9999.0
	var config_node: Node = root.get_node("Config")
	var prev_confirm: bool = config_node.confirm
	config_node.confirm = false

	# Test A: Non-detectors (Cat1, Cat2, Cat3) ignore burrowed rodents & AoE does not hit them.
	var c1: Node2D = await _build_cat_at(map, "Cat1", Vector2(320, 320))
	var c2: Node2D = await _build_cat_at(map, "Cat2", Vector2(448, 320))
	var c3: Node2D = await _build_cat_at(map, "Cat3", Vector2(576, 320))
	_check(c1 != null and c2 != null and c3 != null, "non-detector cats built")

	var b1: PathFollow2D = _spawn_test_mouse(map, "burrow", 150.0, 60.0, 290.0)
	var reg: PathFollow2D = _spawn_test_mouse(map, "regular", 8.0, 40.0, 310.0)
	_check(b1 != null and b1.is_burrowed(), "MouseBurrow spawns burrowed")
	_check(b1.el_mound.visible and !b1.el_body.visible, "burrowed visuals show mound and hide body")

	Engine.time_scale = 4.0
	await _step_frames(45)
	Engine.time_scale = 1.0
	_check(!is_instance_valid(reg) or !reg.alive, "Witch Cat killed nearby regular mouse")
	_check(is_instance_valid(b1) and b1.alive and b1.health == b1.max_health, "burrowed rodent undamaged by Cat1/Cat2 AoE/Cat3")
	_check(c1.target != b1 and c2.target != b1 and c3.target != b1, "non-detectors never target burrowed rodent")

	# Clean up Test A entities.
	c1.on_delete_confirm()
	c2.on_delete_confirm()
	c3.on_delete_confirm()
	if is_instance_valid(b1):
		b1.end()
	await _step_frames(5)

	# Test A2: Freed target in Cat3.grab_target() and aggro_list pruning must not error.
	var c3_freed: Node2D = await _build_cat_at(map, "Cat3", Vector2(320, 320))
	var doomed: PathFollow2D = _spawn_test_mouse(map, "regular", 50.0, 0.0, 300.0)
	await _step_frames(2)
	c3_freed.locked_target = doomed
	if !c3_freed.aggro_list.has(doomed):
		c3_freed.aggro_list.append(doomed)
	if is_instance_valid(doomed.el_tail_follow):
		doomed.el_tail_follow.queue_free()
	doomed.get_parent().remove_child(doomed)
	doomed.free()
	c3_freed.grab_target()
	c3_freed.search_new_target()
	_check(c3_freed.grabbed_target == null and c3_freed.aggro_list.size() == 0, "Cat3 safely handles freed target and prunes aggro_list")
	c3_freed.on_delete_confirm()
	await _step_frames(5)

	# Test B: Detective Cat (Cat4) detects, shoots BulletGlint, flushes with bonus damage,
	# and triggers nearby Cat1 acquisition.
	var cat1_ally: Node2D = await _build_cat_at(map, "Cat1", Vector2(448, 576))
	var b2: PathFollow2D = _spawn_test_mouse(map, "burrow", 240.0, 35.0, 460.0)
	await _step_physics(4)
	_check(cat1_ally.aggro_list.has(b2) and cat1_ally.target == null, "Cat1 tracks burrowed rodent in aggro_list without targeting")

	var detective: Node2D = await _build_cat_at(map, "Cat4", Vector2(448, 320))
	_check(detective != null and detective.can_detect_burrowed, "Detective Cat built with burrow detection")
	var ally_hit_detected: bool = false
	var flushed_by_detective: bool = false
	var hp_after_flush: float = b2.max_health
	var base_detective_dmg: float = detective.damage

	Engine.time_scale = 3.0
	for _step: int in range(80):
		await process_frame
		if is_instance_valid(b2) and !b2.is_burrowed() and !flushed_by_detective:
			flushed_by_detective = true
			hp_after_flush = b2.health
		if is_instance_valid(b2) and cat1_ally.target == b2:
			ally_hit_detected = true
		if flushed_by_detective and ally_hit_detected and is_instance_valid(b2) and b2.health < hp_after_flush:
			break
	Engine.time_scale = 1.0

	_check(flushed_by_detective, "Detective Cat flushed burrowed rodent")
	_check(hp_after_flush < b2.max_health - base_detective_dmg, "flush strike dealt bonus damage above base damage")
	_check(ally_hit_detected and is_instance_valid(b2) and b2.health < hp_after_flush, "nearby Cat1 acquired and damaged newly surfaced rodent")

	detective.on_delete_confirm()
	if is_instance_valid(b2):
		b2.end()
	await _step_frames(5)

	# Test C: Rodent re-burrows after reburrow_delay and non-detector drops target.
	var b3: PathFollow2D = _spawn_test_mouse(map, "burrow", 500.0, 20.0, 480.0)
	b3.reburrow_delay = 0.35
	var did_reveal: bool = b3.reveal(0.35, false)
	await _step_physics(4)
	_check(did_reveal and !b3.is_burrowed(), "exposed rodent surfaces cleanly")
	_check(cat1_ally.target == b3, "Cat1 targets exposed rodent")

	Engine.time_scale = 3.0
	await _step_frames(35)
	Engine.time_scale = 1.0
	_check(b3.is_burrowed(), "un-killed rodent re-burrows after delay")
	_check(cat1_ally.target != b3, "non-detector drops target when rodent re-burrows")

	cat1_ally.on_delete_confirm()
	if is_instance_valid(b3):
		b3.end()
	await _step_frames(5)

	# Test D: Detective Cat 2-branch upgrades + Monocle passive aura.
	var detective2: Node2D = await _build_cat_at(map, "Cat4", Vector2(576, 320))
	var range0: float = detective2.aggro_range
	var dmg0: float = detective2.damage
	var cd0: float = detective2.cooldown

	# Up1 Tier 1: up_lens
	detective2.action_pressed(detective2.el_up1_button)
	_check(detective2.aggro_range > range0 and detective2.reveal_aoe_radius > 0.0, "up_lens expands range and enables AoE flush")
	# Up1 Tier 2: up_monocle
	detective2.action_pressed(detective2.el_up1_button)
	_check(detective2.passive_reveal_aura and detective2.reveal_permanent and detective2.mark_mult > 1.0, "up_monocle activates passive aura and damage mark")
	_check(detective2.el_aura_ring != null and detective2.el_aura_ring.visible, "monocle aura ring visible")
	# Up2 Tier 1: up_deduce
	detective2.action_pressed(detective2.el_up2_button)
	var dmg1: float = detective2.damage
	_check(dmg1 > dmg0 and detective2.cooldown < cd0, "up_deduce increases damage and reduces cooldown")
	# Up2 Tier 2: up_elementary
	detective2.action_pressed(detective2.el_up2_button)
	_check(detective2.damage > dmg1 and detective2.exposed_bonus_mult > 1.0, "up_elementary increases damage and exposed bonus")

	var b4: PathFollow2D = _spawn_test_mouse(map, "burrow", 600.0, 20.0, 560.0)
	Engine.time_scale = 3.0
	await _step_frames(25)
	Engine.time_scale = 1.0
	_check(!b4.is_burrowed() and b4.damage_multiplier > 1.0, "monocle aura auto-reveals and marks burrower")

	if is_instance_valid(b4):
		b4.end()
	detective2.on_delete_confirm()
	await _step_frames(5)

	# Test E: Base BulletGlint uses compact BlastGlint point sparkle (no AoE ring),
	# whereas up_lens adds the AoE reveal pulse and flushes nearby burrowers.
	var actors_node: Node = map.get_node("Actors")
	var blast_anims_seen: Array[String] = []
	var on_actor_added: Callable = func(child: Node) -> void:
		if child.get("anim") != null:
			blast_anims_seen.append(str(child.get("anim")))
	actors_node.child_entered_tree.connect(on_actor_added)

	var detective_blast: Node2D = await _build_cat_at(map, "Cat4", Vector2(576, 320))
	var b_base: PathFollow2D = _spawn_test_mouse(map, "burrow", 200.0, 0.0, 620.0)
	Engine.time_scale = 2.0
	for _f: int in range(180):
		await process_frame
		if blast_anims_seen.has("glint/glint_pop") and !b_base.is_burrowed():
			break
	Engine.time_scale = 1.0
	_check(blast_anims_seen.has("glint/glint_pop") and !blast_anims_seen.has("boom"), "base Detective shot spawns tight BlastGlint without AoE pulse")
	if is_instance_valid(b_base):
		b_base.end()
	await _step_frames(15)

	blast_anims_seen.clear()
	detective_blast.action_pressed(detective_blast.el_up1_button)  # up_lens
	var b_lens_target: PathFollow2D = _spawn_test_mouse(map, "burrow", 200.0, 0.0, 650.0)
	var b_lens_neighbor: PathFollow2D = _spawn_test_mouse(map, "burrow", 200.0, 0.0, 710.0)
	Engine.time_scale = 2.0
	for _f: int in range(240):
		await process_frame
		if blast_anims_seen.has("glint/glint_pop") and blast_anims_seen.has("boom") and !b_lens_neighbor.is_burrowed():
			break
	Engine.time_scale = 1.0
	_check(blast_anims_seen.has("glint/glint_pop") and blast_anims_seen.has("boom") and !b_lens_neighbor.is_burrowed(), "up_lens spawns AoE reveal pulse and flushes nearby burrower")
	actors_node.child_entered_tree.disconnect(on_actor_added)
	if is_instance_valid(b_lens_target):
		b_lens_target.end()
	if is_instance_valid(b_lens_neighbor):
		b_lens_neighbor.end()
	detective_blast.on_delete_confirm()
	await _step_frames(10)

	# 4. Visual showcase screenshot: Detective Cat beside road, one burrowed mound, one flushed mole + "!" mark + point-sparkle impact.
	var showcase_cat: Node2D = await _build_cat_at(map, "Cat4", Vector2(576, 320))
	var showcase_burrowed: PathFollow2D = _spawn_test_mouse(map, "burrow", 140.0, 0.0, 720.0)
	var showcase_exposed: PathFollow2D = _spawn_test_mouse(map, "burrow", 140.0, 0.0, 520.0)
	showcase_exposed.reveal(6.0, false)
	showcase_exposed.apply_mark(1.35, 6.0)
	if is_instance_valid(showcase_cat):
		showcase_cat.target = showcase_burrowed
		showcase_cat.follow_target()
	var impact_fx: Node2D = (load("res://scenes/blast/BlastGlint.tscn") as PackedScene).instantiate() as Node2D
	impact_fx.position = showcase_exposed.get_bullet_target()
	map.get_node("Actors").add_child(impact_fx)
	impact_fx.start()
	await _step_frames(4)

	var tex: ViewportTexture = root.get_texture()
	if tex != null:
		var img: Image = tex.get_image()
		if img != null:
			var err: Error = img.save_png("res://captures/new/burrow_detective.png")
			_check(err == OK, "burrow_detective screenshot saved")
		else:
			print("PLAYTEST BURROW info: viewport image null (headless), skipping screenshot")

	config_node.confirm = prev_confirm
	if is_instance_valid(showcase_burrowed):
		showcase_burrowed.end()
	if is_instance_valid(showcase_exposed):
		showcase_exposed.end()
	if is_instance_valid(current_scene):
		paused = false
		current_scene.queue_free()
		current_scene = null
	await _step_frames(3)
	if _failures > 0:
		print("PLAYTEST BURROW RESULT: FAIL (", _failures, ")")
		quit(1)
		return
	print("PLAYTEST BURROW RESULT: PASS")
	quit(0)
