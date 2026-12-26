extends SceneTree
## End-to-end menu input test: drives real viewport input and asserts that
## Enter opens the level map, a tap does too, the arrow keys move between
## its stops and Enter plays the chosen level. Pass capture=<absolute PNG path> to also
## save a screenshot of the map.

func _init() -> void:
	call_deferred("_run")

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event)
		await process_frame

## Clicks at a position in viewport coordinates, whatever the window size and stretch.
func _click(position: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = position
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)
		await process_frame

## Taps like a finger: the touch goes through Input, which turns it into a click for the buttons.
func _tap(control: Control) -> void:
	for down: bool in [true, false]:
		var event: InputEventScreenTouch = InputEventScreenTouch.new()
		event.position = root.get_final_transform() * control.get_global_rect().get_center()
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
		await process_frame

func _fail(message: String) -> void:
	push_error("MENU TEST FAILED: " + message)
	quit(1)

func _run() -> void:
	create_timer(20.0).timeout.connect(func() -> void: quit(1))
	var actions: Array[InputEvent] = InputMap.action_get_events("ui_accept")
	assert(actions.size() >= 3, "ui_accept lost its default bindings")
	var has_enter: bool = false
	for action: InputEvent in actions:
		var key: InputEventKey = action as InputEventKey
		if key and key.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			has_enter = true
	assert(has_enter, "ui_accept has no keyboard binding")
	root.get_node("Config").call("set_unlock_all", true)
	var hasty: Node = load("res://scenes/maps/MainScene.tscn").instantiate()
	root.add_child(hasty)
	await create_timer(0.1).timeout
	await _tap(hasty.get_node("CanvasLayer/MainMenu/Buttons/PlayButton") as Button)
	await create_timer(0.8).timeout
	assert(hasty.get("state") == 1, "A tap right after the title opened got lost")
	print("PASS: a tap works while the title is still coming in")
	hasty.free()
	var scene: Node = load("res://scenes/maps/MainScene.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await create_timer(0.7).timeout
	var play: Button = scene.get_node("CanvasLayer/MainMenu/Buttons/PlayButton") as Button
	assert(root.gui_get_focus_owner() == play, "Main menu did not focus its play button")
	await _key(KEY_ENTER)
	await create_timer(0.7).timeout
	assert(scene.get("state") == 1, "Enter on the play button did not open the map")
	print("PASS: Enter opens the map")
	assert(not play.is_visible_in_tree(), "The title's buttons can still be clicked behind the map")
	var back: Button = scene.get_node("CanvasLayer/LevelMap/BackButton") as Button
	await _click(back.get_global_rect().get_center())
	await create_timer(0.7).timeout
	assert(scene.get("state") == 0 and play.is_visible_in_tree(), "Back did not return to the title")
	assert(root.gui_get_focus_owner() == play, "The title did not focus its play button again")
	print("PASS: Back returns to the title")
	await _tap(play)
	await create_timer(0.7).timeout
	assert(scene.get("state") == 1 and not play.is_visible_in_tree(), "Tapping Play did not open the map")
	print("PASS: a tap opens the map")
	var stops: Control = scene.get_node("CanvasLayer/LevelMap/Stage/Stops") as Control
	var start: Button = scene.get_node("CanvasLayer/LevelMap/Stage/StartButton") as Button
	assert(root.gui_get_focus_owner() == start and scene.get("el_map").get("ready_level") == "Map01", "The map did not offer the next level")
	await _key(KEY_RIGHT)
	assert(root.gui_get_focus_owner() == stops.get_node("Map02"), "The right arrow did not lead to level 2")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("capture="):
			await RenderingServer.frame_post_draw
			var image: Image = root.get_texture().get_image()
			if image == null or image.save_png(argument.trim_prefix("capture=")) != OK:
				push_error("MENU TEST FAILED: capture could not be saved")
				quit(1)
				return
			print("CAPTURE saved")
	await _key(KEY_RIGHT)
	assert(root.gui_get_focus_owner() == stops.get_node("Map03"), "The right arrow did not lead to level 3")
	await _key(KEY_UP)
	assert(root.gui_get_focus_owner() == stops.get_node("Map08"), "The up arrow did not lead to the upper road")
	await _key(KEY_DOWN)
	assert(root.gui_get_focus_owner() == stops.get_node("Map03"), "The down arrow did not lead back")
	await _key(KEY_ENTER)
	# The van drives there, then the start button waits for another Enter.
	await create_timer(2.0).timeout
	if current_scene != scene or root.gui_get_focus_owner() != start:
		push_error("MENU TEST FAILED: Enter did not bring the van and the start button")
		quit(1)
		return
	print("PASS: Enter sends the van to the focused level")
	await _key(KEY_ENTER)
	await create_timer(0.5).timeout
	if current_scene == null or current_scene.scene_file_path != "res://scenes/maps/Map03.tscn":
		push_error("MENU TEST FAILED: Enter did not start the level")
		quit(1)
		return
	print("PASS: Enter on the start button plays the level")
	current_scene.queue_free()
	current_scene = null
	await process_frame
	await process_frame
	print("MENU TEST completed")
	quit(0)
