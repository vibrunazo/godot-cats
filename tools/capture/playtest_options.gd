extends "res://tools/capture/map_playtest.gd"

## Gameplay test harness (not shipped): checks the options on the title and in the pause menu, whether they are kept, and
## that the back button of a phone goes back a step everywhere instead of closing the game. Saves pictures of the
## options on a phone and a tablet in captures/new.
##     python tools/capture/run_playtests.py options

const SHAPES: Dictionary[String, Vector2i] = {"phone": Vector2i(1664, 768), "tablet": Vector2i(1280, 960)}
const SAVE: String = "user://playtest_settings.cfg"
## Sound groups every sound has to be in, so that one of the two sliders changes it.
const HEARD_BY: Dictionary[String, Array] = {"music": [&"music", &"jingles"], "sound": [&"sfx", &"ui"]}


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _open(scene: String) -> Node:
	if current_scene != null:
		current_scene.free()
	paused = false
	var opened: Node = (load(scene) as PackedScene).instantiate()
	root.add_child(opened)
	current_scene = opened
	# Frames as well as time, since the first one takes long on a busy computer.
	for i: int in range(15):
		await process_frame
	await _wait(0.4)
	return opened


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


## What Android sends when the player swipes from the edge of the screen, or for the back button with `held` seconds
## between pressing it and letting go.
func _go_back(held: float = -1.0) -> void:
	await _wait(0.25)
	var global: Node = root.get_node("Global")
	global.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	if held >= 0.0:
		await _press_back_key(true)
		await _wait(held)
		await _press_back_key(false)
		global.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	Input.flush_buffered_events()
	await process_frame
	await process_frame


func _press_back_key(down: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_BACK
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame


func _drag(slider: Control, share: float) -> void:
	var place: Vector2 = slider.get_global_transform() * slider.get_knob_place()
	var goal: Vector2 = slider.global_position + Vector2(slider.size.x * share, slider.size.y / 2.0)
	for step: Array in [[place, true], [place.lerp(goal, 0.5), null], [goal, null], [goal, false]]:
		if step[1] == null:
			var motion: InputEventMouseMotion = InputEventMouseMotion.new()
			motion.position = step[0]
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(motion, true)
		else:
			var event: InputEventMouseButton = InputEventMouseButton.new()
			event.position = step[0]
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = step[1]
			root.push_input(event, true)
		await process_frame


func _get_volume(bus: StringName) -> float:
	var index: int = AudioServer.get_bus_index(bus)
	return 0.0 if AudioServer.is_bus_mute(index) else AudioServer.get_bus_volume_linear(index)


## Whether every group of one slider is as loud as it should be, in terms of the others.
func _hears(kind: String, test: Callable) -> bool:
	return HEARD_BY[kind].all(func(bus: StringName) -> bool: return test.call(_get_volume(bus)))


func _fits(options: Node) -> Array[String]:
	var wrong: Array[String] = []
	var parts: Array[Node] = options.find_children("*", "Label", true, false) + options.find_children("*", "Button", true, false)
	for part: Control in parts:
		var text: String = part.tr(part.text)
		if text.is_empty() or not part.is_visible_in_tree() or part.get_parent() == options.el_credits_list:
			continue
		var font: Font = part.get_theme_font("font")
		var font_size: int = part.get_theme_font_size("font_size")
		var room: Vector2 = part.size
		if part is Button:
			room.x -= 44.0 + (58.0 if (part as Button).icon != null else 0.0)
		var fits: bool = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= room.x
		if part is Label and (part as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			fits = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, room.x, font_size).y <= room.y
		if not fits or text.contains("_"):
			wrong.append("%s: %s" % [part.name, text])
	return wrong


func _is_on_screen(options: Node) -> bool:
	var screen: Rect2 = options.get_viewport_rect()
	return [options.el_board, options.el_sign].all(func(part: Control) -> bool: return screen.encloses(part.get_global_rect().grow(-9.0)))


func _test_title() -> void:
	var main: Node = await _open(MAIN)
	await _click(_middle(main.el_mainmenu.get_node("Buttons/SettingsButton")))
	await _wait(0.6)
	var options: Node = main.el_options
	_check(options.visible and not main.el_mainmenu.is_visible_in_tree(), "Settings on the title opens the options")
	var wrong: Array[String] = []
	for language: String in options.LANGUAGES:
		await _click(_middle(options._get_language_button(language)))
		_check(_config.get_language() == language and TranslationServer.get_locale() == language, "a tap changes the language to %s" % language)
		for page: int in options.Page.values():
			options._show_page(page)
			await process_frame
			wrong.append_array(_fits(options))
			await _shoot("options_%d_%s" % [page, language])
		options._show_page(options.Page.OPTIONS)
		await process_frame
	_check(wrong.is_empty(), "every text is there and fits %s" % str(wrong))
	for shape: String in SHAPES:
		await _resize(SHAPES[shape])
		_check(_is_on_screen(options), "everything is on the screen of a %s" % shape)
		await _shoot("options_%s" % shape)
	await _resize(SHAPES["phone"])
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
		for i: int in range(9):
			for down: bool in [true, false]:
				var event: InputEventAction = InputEventAction.new()
				event.action = action
				event.pressed = down
				root.push_input(event)
			if not options.is_ancestor_of(root.gui_get_focus_owner()):
				wrong.append(str(root.gui_get_focus_owner()))
	_check(wrong.is_empty(), "the arrow keys stay inside the options %s" % str(wrong))


func _test_volumes() -> void:
	var options: Node = current_scene.el_options
	_config.set_music_volume(1.0)
	_config.set_sound_volume(1.0)
	options.open()
	await _wait(0.6)
	_check(_hears("music", func(loud: float) -> bool: return is_equal_approx(loud, 1.0)) and _hears("sound", func(loud: float) -> bool: return is_equal_approx(loud, 1.0)), "at the right end everything is as loud as it was mixed")
	await _drag(options.el_music, 0.5)
	_check(_hears("music", func(loud: float) -> bool: return loud > 0.05 and loud < 0.6), "the music slider turns the music down, also after a battle")
	_check(_hears("sound", func(loud: float) -> bool: return is_equal_approx(loud, 1.0)), "and leaves the other sounds alone")
	await _drag(options.el_sound, 0.0)
	_check(_hears("sound", func(loud: float) -> bool: return loud == 0.0), "the sound slider silences all other sounds at its left end")
	_check(_hears("music", func(loud: float) -> bool: return loud > 0.05), "and leaves the music alone")
	_check(options.el_audio_sound.playing, "it lets the player hear how loud that is")


## Sounds outside of the groups would ignore both sliders.
func _test_groups() -> void:
	var stray: Array[String] = []
	var known: Array = HEARD_BY["music"] + HEARD_BY["sound"]
	for folder: String in ["res://scenes", "res://scenes/UI", "res://scenes/cats", "res://scenes/maps", "res://scenes/blast"]:
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() != "tscn":
				continue
			var node: Node = (load(folder.path_join(file)) as PackedScene).instantiate()
			for player: Node in node.find_children("*", "AudioStreamPlayer", true, false) + node.find_children("*", "AudioStreamPlayer2D", true, false):
				if not known.has(player.bus):
					stray.append("%s %s" % [file, player.name])
			node.free()
	_check(stray.is_empty(), "every sound follows one of the sliders %s" % str(stray))


func _test_saving() -> void:
	_config.save_path = SAVE
	var options: Node = current_scene.el_options
	await _click(_middle(options.el_confirm))
	_check(not _config.confirm, "the switch turns the question before upgrades off")
	await _click(_middle(options.el_main_button))
	_check(not options.visible or options.closing, "Done closes the options")
	_check(current_scene.el_mainmenu.is_visible_in_tree(), "and the title is back")
	var chosen: Array = [_config.music_volume, _config.sound_volume, _config.confirm, _config.language]
	_config.set_music_volume(1.0)
	_config.set_sound_volume(1.0)
	_config.confirm = true
	_config.language = ""
	_config.load_settings()
	_check([_config.music_volume, _config.sound_volume, _config.confirm, _config.language] == chosen, "all of it is remembered %s" % str(chosen))
	_check(_hears("sound", func(loud: float) -> bool: return loud == 0.0), "and heard again when the game starts")
	_config.save_path = ""
	DirAccess.remove_absolute(SAVE)
	_config.confirm = true
	_config.set_music_volume(1.0)
	_config.set_sound_volume(1.0)


func _test_starting_over() -> void:
	_win(3)
	(load("res://scenes/UI/LevelMap.gd") as Script).set("newest_level", _levels[3])
	(load("res://scenes/UI/LevelMap.gd") as Script).set("van_level", _levels[3])
	var main: Node = await _open(MAIN)
	var options: Node = main.el_options
	main.el_mainmenu.settings_pressed.emit()
	await _wait(0.6)
	var stars: int = _progress.get_total_stars()
	await _click(_middle(options.el_red_button))
	_check(options.page == options.Page.START_OVER and _progress.get_total_stars() == stars, "starting over asks first")
	_check(options.el_question.text.contains(str(stars)), "and says how many stars are at stake")
	await process_frame
	await _click(_middle(options.el_main_button))
	_check(options.page == options.Page.OPTIONS and _progress.get_total_stars() == stars, "keeping them changes nothing")
	await process_frame
	await _click(_middle(options.el_red_button))
	await process_frame
	await _click(_middle(options.el_red_button))
	_check(_progress.get_total_stars() == 0 and not _progress.is_unlocked(_levels[1]), "erasing them locks the levels again")
	_check(options.el_red_button.disabled, "then there is nothing left to erase")
	options.back()
	main._on_MainMenu_play_pressed()
	await _wait(0.7)
	_check(main.el_map.van_level == _levels[0] and main.el_map.van_tween == null, "and the van waits at the first job")


func _test_back() -> void:
	var main: Node = current_scene
	await _go_back()
	await _wait(0.7)
	_check(main.state == main.State.START and main.el_mainmenu.is_visible_in_tree(), "back leads from the map to the title")
	main.el_mainmenu.settings_pressed.emit()
	await _wait(0.5)
	await _click(_middle(main.el_options.el_credits_button))
	_check(main.el_options.page == main.el_options.Page.CREDITS, "the credits open")
	await _go_back()
	_check(main.el_options.page == main.el_options.Page.OPTIONS and not main.el_options.closing, "back leads from the credits to the options")
	for held: float in [0.0, 0.5]:
		await _click(_middle(main.el_options.el_credits_button))
		await _go_back(held)
		_check(main.el_options.page == main.el_options.Page.OPTIONS and not main.el_options.closing, "only one step for a button held %s s" % held)
	await _go_back()
	_check(main.el_options.closing and main.el_mainmenu.visible, "and from there to the title")


func _test_battle() -> void:
	var battle: Node = await _open("res://scenes/maps/Map02.tscn")
	var pause: Node = battle.el_pause
	await _go_back()
	_check(paused and pause.visible, "back pauses a battle")
	await _wait(0.6)
	await _shoot("options_pause")
	await _click(_middle(pause.get_node("HBoxContainer/SettingsButton")))
	await _wait(0.9)
	var options: Node = pause.el_options
	_check(options.visible and not pause.el_buttons.visible, "the pause menu opens the options too")
	_check(not options.el_red_button.visible, "without starting over")
	_check(_get_volume(&"game") < 0.01, "the battle is silent")
	await _drag(options.el_music, 0.6)
	_check(_get_volume(&"game") > 0.9 and battle.get_node("AudioMusic").playing, "but its music is heard while the slider moves")
	await _shoot("options_battle")
	var before: String = battle.action_buttons[0].el_tooltip.el_desc.text
	await _click(_middle(options._get_language_button("en" if _config.get_language() == "pt_BR" else "pt_BR")))
	_check(battle.action_buttons[0].el_tooltip.el_desc.text != before, "the tooltips of the battle change their language too")
	await _go_back()
	_check(paused and pause.visible and pause.el_buttons.visible and _get_volume(&"game") < 0.01, "back leads to the pause menu")
	await _wait(0.3)
	await _go_back()
	_check(not paused, "and then on with the battle")
	await _wait(1.0)
	_check(_get_volume(&"game") > 0.9, "which is heard again")
	battle.life = 0.0
	battle.game_over()
	await _wait(1.2)
	_check(battle.el_report.visible, "a lost battle shows the report")
	await _go_back()
	await _wait(0.3)
	_check(current_scene != null and current_scene.scene_file_path == MAIN, "back leads from the report to the map")
	paused = false
	_config.set_music_volume(1.0)


func _test() -> void:
	await _resize(SHAPES["phone"])
	_check(not ProjectSettings.get_setting("application/config/quit_on_go_back"), "the back button does not close the game by itself")
	_test_groups()
	await _test_title()
	await _test_volumes()
	await _test_saving()
	await _test_starting_over()
	await _test_back()
	await _test_battle()
