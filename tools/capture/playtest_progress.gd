extends SceneTree

## Gameplay test harness (not shipped): wins and loses levels and checks what the game remembers of it, which levels
## that opens, and what the level map and the win screen show. Works on files of its own, never on the real save.
## Saves a picture of the win screen in captures/new. `playtest_map.gd` covers the map itself.

const FIRST: String = "Map01"
const MAIN: String = "res://scenes/maps/MainScene.tscn"
const TEST_SAVE: String = "user://playtest_progress.cfg"
const TEST_SETTINGS: String = "user://playtest_settings.cfg"

var _failures: int = 0
var _progress: Node
var _config: Node
var _levels: Array[String] = []


func _init() -> void:
	_safety_limit()
	call_deferred("_run")


func _safety_limit() -> void:
	await create_timer(50.0, true, false, true).timeout
	print("PLAYTEST PROGRESS TIMEOUT: process exceeded safety limit")
	_remove_files()
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST PROGRESS ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST PROGRESS FAIL: ", label)


func _remove_files() -> void:
	for path: String in [TEST_SAVE, TEST_SETTINGS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _shoot(file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/new"))
	root.get_texture().get_image().save_png("res://captures/new/%s.png" % file)


## Opens a scene as the current one, like the game does.
func _open(path: String) -> Node:
	if current_scene != null:
		current_scene.free()
	paused = false
	var scene: Node = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	for i: int in range(3):
		await process_frame
	return scene


## Opens the main scene and its level map.
func _open_level_map() -> Node:
	var main: Node = await _open(MAIN)
	await create_timer(0.5).timeout
	main.call("_on_MainMenu_play_pressed")
	await create_timer(0.8).timeout
	return main.get("el_map")


## Clicks on a control like a player would.
func _click(control: Control) -> void:
	var point: Vector2 = control.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func _open_levels() -> Array[String]:
	return _levels.filter(func(level: String) -> bool: return _progress.is_unlocked(level))


func _filled(stars: Node) -> int:
	return stars.call("_places").filter(func(place: TextureRect) -> bool: return place.texture == stars.get("STAR")).size()


func _test_rating() -> void:
	var shares: Array = _progress.STAR_SHARES
	_check(_progress.rate(0.0, 20.0) == 0, "losing all the cheese gives no star")
	_check(_progress.rate(0.2, 20.0) == 1, "winning with the last crumb gives one star")
	_check(_progress.rate(20.0, 20.0) == _progress.MAX_STARS, "losing no cheese gives every star")
	for i: int in shares.size():
		_check(_progress.rate(shares[i] * 100.0, 100.0) == i + 2, "keeping %d%% gives %d stars" % [shares[i] * 100.0, i + 2])
		_check(_progress.rate(shares[i] * 100.0 - 1.0, 100.0) == i + 1, "keeping a little less gives %d" % (i + 1))


func _test_unlocking() -> void:
	_check(_open_levels() == [FIRST], "a new player finds only the first level open")
	_check(_progress.get_current_level() == FIRST, "and starts with it")
	_progress.record_win(FIRST, 2)
	_check(_open_levels() == _levels.slice(0, 2), "winning a level opens the next one and no more")
	_check(_progress.get_current_level() == _levels[1], "the next level is the one to go on with")
	_progress.record_win(FIRST, 1)
	_check(_progress.get_stars(FIRST) == 2, "a worse result keeps the better one")
	_progress.record_win(FIRST, 3)
	_check(_progress.get_stars(FIRST) == 3, "a better result replaces it")
	_progress.record_win("Nowhere", 3)
	_check(_open_levels() == _levels.slice(0, 2), "an unknown level changes nothing")
	_config.set_unlock_all(true)
	_check(_open_levels() == _levels, "a test build can open every level")
	_check(_progress.get_current_level() == _levels[1], "which leaves the progress as it was")
	_config.set_unlock_all(false)
	_check(_open_levels() == _levels.slice(0, 2), "and lock them again")
	for level: String in _levels:
		_progress.record_win(level, 1)
	_check(_progress.get_current_level() == _levels[-1], "with every level won, the last one stays chosen")


func _test_saving() -> void:
	_progress.save_path = TEST_SAVE
	_config.save_path = TEST_SETTINGS
	_progress.reset()
	_progress.record_win(FIRST, 2)
	_progress.set("_stars", {} as Dictionary[String, int])
	_progress.load_progress()
	_check(_progress.get_stars(FIRST) == 2, "stars are still there after a restart")
	_check(not FileAccess.file_exists(TEST_SAVE + ".new"), "saving leaves no draft behind")
	var damaged: FileAccess = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	damaged.store_string("[stars\nMap01=")
	damaged.close()
	Engine.print_error_messages = false
	_progress.load_progress()
	Engine.print_error_messages = true
	_check(_open_levels() == [FIRST], "a damaged file starts over instead of stopping the game")
	_progress.record_win(FIRST, 3)
	_progress.load_progress()
	_check(_progress.get_stars(FIRST) == 3, "and can be saved again")
	_config.set_language("pt_BR")
	TranslationServer.set_locale("en")
	_config.language = ""
	_config.load_settings()
	_check(TranslationServer.get_locale() == "pt_BR", "the chosen language comes back after a restart")
	_progress.reset()
	_check(_config.language == "pt_BR", "starting over keeps the settings")


func _test_map() -> void:
	_progress.reset()
	_progress.record_win(_levels[0], 3)
	_progress.record_win(_levels[1], 1)
	var map: Node = await _open_level_map()
	var next: Button = map.get_stop(_levels[2])
	var locked: Button = map.get_stop(_levels[3])
	_check(root.gui_get_focus_owner() == map.el_start and map.ready_level == _levels[2], "the map opens on the first level not won")
	_check(_filled(map.get_stop(_levels[0]).el_stars) == 3 and _filled(map.get_stop(_levels[1]).el_stars) == 1, "won levels show their stars")
	_check(map.el_total.text == "4/%d" % (_levels.size() * _progress.MAX_STARS), "and the map counts all of them")
	_check(locked.el_lock.visible and not locked.el_stars.visible and locked.focus_mode == Control.FOCUS_NONE, "a locked level shows a padlock")
	_check(not next.el_lock.visible and next.el_number.text == "3", "an open one its number")
	map.play_level(_levels[3])
	await process_frame
	await process_frame
	_check(current_scene.scene_file_path == MAIN, "a locked level cannot be started")
	var english: String = next.accessibility_name
	TranslationServer.set_locale("en")
	await process_frame
	_check(next.accessibility_name != english and next.accessibility_name.contains("3"), "level names follow the language")
	TranslationServer.set_locale("pt_BR")
	_check(map.el_unlock.visible == OS.is_debug_build(), "only test builds show the unlock switch")
	await _click(map.el_unlock)
	_check(not locked.el_lock.visible and _open_levels() == _levels, "the switch opens every level")
	map.get_stop(_levels[-1]).grab_focus()
	await _click(map.el_unlock)
	_check(locked.el_lock.visible and root.gui_get_focus_owner() == map.el_start and map.ready_level == _levels[2], "locking them again goes back to the reached level")


func _test_win(level: String, share: float) -> void:
	var map: Node = await _open("res://scenes/maps/%s.tscn" % level)
	map.life = map.max_life * share
	var stars: int = _progress.rate(map.life, map.max_life)
	map.win()
	map.win()
	_check(_progress.get_stars(level) == stars, "winning %s saves its %d stars at once" % [level, stars])
	await create_timer(5.0, true, false, true).timeout
	_check(map.el_win.visible and paused, "the win screen opens")
	_check(_filled(map.el_win.el_stars) == stars, "and counts up to %d stars" % stars)


func _test_loss() -> void:
	_progress.reset()
	var map: Node = await _open("res://scenes/maps/%s.tscn" % FIRST)
	map.add_life(-map.max_life)
	await create_timer(1.0, true, false, true).timeout
	_check(map.el_game_over.visible and _progress.get_stars(FIRST) == 0, "losing gives no stars")
	_check(_open_levels() == [FIRST], "and opens no level")
	map.el_game_over.call("_on_ExitButton_pressed")
	await process_frame
	await process_frame
	_check(current_scene.scene_file_path == MAIN and current_scene.el_map.is_visible_in_tree() and not paused, "Exit leads back to the map")


func _run() -> void:
	_progress = root.get_node("Progress")
	_config = root.get_node("Config")
	_levels.assign(root.get_node("GameData").LEVELS)
	_check(_progress.save_path.is_empty() and _config.save_path.is_empty(), "test runs leave the real save alone")
	var files: Array[String] = []
	for file: String in DirAccess.get_files_at("res://scenes/maps"):
		if file.begins_with("Map") and file.get_extension() == "tscn" and file != "Map.tscn":
			files.append(file.get_basename())
	files.sort()
	var listed: Array[String] = _levels.duplicate()
	listed.sort()
	_check(files == listed, "every level's scene is in the order of levels")
	_test_rating()
	_test_unlocking()
	_test_saving()
	await _test_map()
	await _test_loss()
	await _test_win(FIRST, 0.6)
	await _shoot("progress_win")
	current_scene.call("_on_NextButton_pressed")
	await process_frame
	await process_frame
	_check(current_scene.scene_file_path == MAIN and current_scene.el_map.is_visible_in_tree(), "Next leads to the map")
	_check(current_scene.el_map.modulate.a == 1.0 and not current_scene.el_mainmenu.visible, "without showing the title first")
	_check(root.gui_get_focus_owner() == current_scene.el_map.get_stop(_levels[1]), "where the level it opened is chosen")
	await _test_win(_levels[-1], 1.0)
	current_scene.call("_on_NextButton_pressed")
	await process_frame
	await process_frame
	_check(current_scene.scene_file_path == MAIN and current_scene.el_map.is_visible_in_tree(), "after the last level too")
	paused = false
	_remove_files()
	print("PLAYTEST PROGRESS RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
