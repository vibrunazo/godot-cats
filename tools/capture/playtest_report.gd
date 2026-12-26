extends SceneTree

## Gameplay test harness (not shipped): checks the report after a battle. Whether every review, tip and introduction fits
## its place in both languages, who is introduced or blamed, and where the buttons lead. Saves pictures of it on a phone
## and a tablet in captures/new.
##     python tools/capture/run_playtests.py report

const MAIN: String = "res://scenes/maps/MainScene.tscn"
const SHAPES: Dictionary[String, Vector2i] = {"phone": Vector2i(1664, 768), "tablet": Vector2i(1280, 960)}

var _failures: int = 0
var _progress: Node
var _game_data: Node


func _init() -> void:
	_safety_limit()
	call_deferred("_run")


func _safety_limit() -> void:
	await create_timer(50.0, true, false, true).timeout
	print("PLAYTEST REPORT TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST REPORT ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST REPORT FAIL: ", label)


func _shoot(file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/new"))
	root.get_texture().get_image().save_png("res://captures/new/%s.png" % file)


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


## Presses and lets go within one frame. With a frame in between, the click got lost now and then while other tests opened
## their windows, since Windows then tells this one about its focus and the real mouse.
func _click(button: Control) -> void:
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame


## Gives the window another size and waits until pictures of it have that size too, which takes a while on a busy
## computer. Gives up after three seconds, as a window can be larger than the screen allows.
func _resize(size: Vector2i) -> void:
	root.size = size
	var since: int = Time.get_ticks_msec()
	var steady: int = 0
	while steady < 8 and Time.get_ticks_msec() - since < 3000:
		await process_frame
		await RenderingServer.frame_post_draw
		var picture: Image = root.get_texture().get_image()
		steady = steady + 1 if picture == null or picture.get_size() == size else 0


func _open(level: String) -> Node:
	if current_scene != null:
		current_scene.free()
	paused = false
	var battle: Node = (load("res://scenes/maps/%s.tscn" % level) as PackedScene).instantiate()
	root.add_child(battle)
	current_scene = battle
	await process_frame
	return battle


## Whether the text of a label exists and fits into it. One that wraps needs all of its lines, the others their width.
func _fits(label: Label) -> bool:
	var text: String = label.tr(label.text)
	if text.is_empty() or text == label.text and text.contains("_"):
		return false
	var font: Font = label.get_theme_font("font")
	var size: int = label.get_theme_font_size("font_size")
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= label.size.x
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, label.size.x, size).y <= label.size.y


## Goes through everything the report can say, in both languages.
func _test_texts() -> void:
	var battle: Node = await _open("Map01")
	_check(not battle.el_pause.visible and not battle.el_report.visible, "a level starts without a menu over it")
	var report: Node = battle.el_report
	report.show()
	var wrong: Array[String] = []
	for language: String in ["en", "pt_BR"]:
		TranslationServer.set_locale(language)
		for level: String in _game_data.LEVELS:
			for stars: int in range(4):
				report._write_review(level, stars)
				if not _fits(report.el_review) or not _fits(report.el_client) or report.el_review.text.contains("review_") or report.el_client.text.contains("client_"):
					wrong.append("%s review %s %d" % [language, level, stars])
			var cat: String = _game_data.get_next_cat(level)
			if not cat.is_empty():
				report._show_new_cat(cat)
				await process_frame
				if not (_fits(report.el_heading) and _fits(report.el_name) and _fits(report.el_text)):
					wrong.append("%s introduction of %s" % [language, cat])
		for kind: String in _game_data.MOUSE_ANSWERS:
			report._show_thief(kind, Array(_game_data.cat_data.keys(), TYPE_STRING, &"", null))
			await process_frame
			if not (_fits(report.el_heading) and _fits(report.el_name) and _fits(report.el_text)):
				wrong.append("%s tip for %s" % [language, kind])
		for title: String in ["report_won", "report_lost"]:
			report.el_title.text = title
			if not _fits(report.el_title):
				wrong.append("%s %s" % [language, title])
		for words: Array in [[report.el_button, "menu_next"], [report.el_button, "report_retry"], [report.el_side_button, "report_again"], [report.el_side_button, "report_map"]]:
			var button: Button = words[0]
			var wide: float = button.get_theme_font("font").get_string_size(tr(words[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
			if wide > button.size.x - 48.0:
				wrong.append("%s button %s" % [language, words[1]])
		report.el_score.text = tr("report_saved").format([50, 50])
		for goal: String in [tr("report_more").format([50]), tr("report_all")]:
			report.el_goal.text = goal
			var line: Control = report.el_score.get_parent()
			if line.get_combined_minimum_size().x > line.size.x:
				wrong.append("%s score with %s" % [language, goal])
	_check(wrong.is_empty(), "every text is there and fits %s" % str(wrong))
	TranslationServer.set_locale("en")
	report._show_thief("burrow", Array(["Cat1", "Cat2"], TYPE_STRING, &"", null))
	_check(report.el_text.text == "tip_regular", "no tip names a cat that is not on offer")


func _is_on_screen(report: Node) -> bool:
	var screen: Rect2 = report.get_viewport_rect()
	for part: Control in [report.el_sign, report.el_board, report.el_button, report.el_side_button, report.el_medal, report.el_note]:
		if part.is_visible_in_tree() and not screen.encloses(part.get_global_transform() * Rect2(Vector2.ZERO, part.size).grow(-9.0)):
			return false
	return true


func _win(level: String, share: float) -> Node:
	var battle: Node = await _open(level)
	battle.life = battle.max_life * share
	battle.win()
	while not battle.el_report.visible:
		await process_frame
	return battle.el_report


func _test_win() -> void:
	_progress.reset()
	var report: Node = await _win("Map01", 1.0)
	_check(paused and report.won, "winning stops the battle and opens the report")
	var none: bool = root.gui_get_focus_owner() == null
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	_check(none and root.gui_get_focus_owner() == report.el_button and paused, "the first key picks a button")
	root.gui_release_focus()
	await _wait(1.9)
	await _shoot("report_won_early")
	await _wait(2.6)
	_check(report.el_side.visible and report.el_name.text == _game_data.cat_data[_game_data.NEW_CATS["Map02"][0]].full_name, "the first win introduces the cat of the next level")
	_check(report.el_review.visible_ratio == 1.0 and report.el_note.modulate.a == 1.0 and report.el_figure.modulate == Color.WHITE, "the review is written and the cat in the light")
	_check(report.el_score.text.contains(str(int(current_scene.max_life))) and not report.el_goal.text.is_empty(), "it tells how much cheese was saved")
	for shape: String in SHAPES:
		await _resize(SHAPES[shape])
		_check(_is_on_screen(report), "everything fits on a %s" % shape)
		await _shoot("report_won_%s" % shape)
	await _resize(SHAPES["phone"])
	await _click(report.el_side_button)
	await process_frame
	await process_frame
	_check(current_scene.scene_file_path.contains("Map01") and not paused, "Play again starts the level once more")
	report = await _win("Map01", 0.6)
	await _wait(3.0)
	_check(not report.el_side.visible, "winning again introduces nobody")
	_check(report.el_goal.text.contains(str(ceili(_progress.STAR_SHARES[1] * current_scene.max_life))), "and tells what the next star takes")
	await _shoot("report_won_again")
	await _click(report.el_button)
	await process_frame
	await process_frame
	_check(current_scene.scene_file_path == MAIN and current_scene.el_map.is_visible_in_tree() and not paused, "Next leads to the map")


func _test_loss() -> void:
	var battle: Node = await _open("Map05")
	var kinds: Array[String] = []
	for kind: String in _game_data.mouse_scenes:
		var mouse: Node = _game_data.get_mouse_scene(kind).instantiate()
		kinds.append(mouse.get_kind())
		mouse.free()
	_check(kinds.all(func(kind: String) -> bool: return _game_data.MOUSE_ANSWERS.has(kind)), "every mouse has a cat that answers it %s" % str(kinds))
	for i: int in range(3):
		battle.spawn_new_mouse(40.0, 60.0, "kangaroo" if i > 0 else "regular")
	await process_frame
	for mouse: Node in battle.el_path.get_children():
		if mouse.has_method("get_kind"):
			battle._on_mouse_reached_cheese(mouse)
	_check(battle.get_main_thief() == "kangaroo", "it remembers which mice took the most")
	battle.add_life(-battle.max_life)
	battle.add_life(-1.0)
	var report: Node = battle.el_report
	while not report.visible:
		await process_frame
	await _wait(3.6)
	_check(not report.won and report.el_name.text == "mouse_kangaroo" and report.el_text.text == "tip_kangaroo", "losing names them, with a tip")
	_check(report.el_figure.modulate == Color.WHITE and report.el_note.modulate.a == 1.0, "and shows them")
	for shape: String in SHAPES:
		await _resize(SHAPES[shape])
		_check(_is_on_screen(report), "everything fits on a %s" % shape)
		await _shoot("report_lost_%s" % shape)
	await _resize(SHAPES["phone"])
	await _click(report.el_button)
	await process_frame
	await process_frame
	_check(current_scene.scene_file_path.contains("Map05") and not paused, "Try again starts the level once more")


func _run() -> void:
	_progress = root.get_node("Progress")
	_game_data = root.get_node("GameData")
	TranslationServer.set_locale("en")
	await _resize(SHAPES["phone"])
	await _test_texts()
	await _test_win()
	await _test_loss()
	paused = false
	print("PLAYTEST REPORT RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
