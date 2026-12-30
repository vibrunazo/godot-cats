extends SceneTree

## What the gameplay tests of the level map share: opening the map, tapping on it and comparing pictures of it. The tests
## are in playtest_map.gd and playtest_van.gd, two files so that they can run at the same time.

const MAIN: String = "res://scenes/maps/MainScene.tscn"

var _failures: int = 0
var _progress: Node
var _config: Node
var _levels: Array[String] = []


func _init() -> void:
	_safety_limit()
	call_deferred("_run")


func _safety_limit() -> void:
	await create_timer(50.0, true, false, true).timeout
	print("PLAYTEST MAP TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST MAP ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST MAP FAIL: ", label)


func _shoot(file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/new"))
	root.get_texture().get_image().save_png("res://captures/new/%s.png" % file)


## Opens the title as the current scene and then its map, which has finished fading in.
func _open_map() -> Node:
	if current_scene != null:
		current_scene.free()
	var main: Node = (load(MAIN) as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	main.call("_on_MainMenu_play_pressed")
	while (main.get_node("Anim") as AnimationPlayer).is_playing():
		await process_frame
	return main.get("el_map")


## Presses and lets go within one frame. With a frame in between, the click got lost now and then while other tests opened
## their windows, since Windows then tells this one about its focus and the real mouse.
func _click(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await process_frame
	await process_frame


## Where a stop's medallion is on the screen, with its stars.
func _medal(stop: Control) -> Rect2:
	var middle: Vector2 = stop.el_medal.get_global_transform() * Vector2.ZERO
	return Rect2(middle - Vector2(42.0, 40.0), Vector2(84.0, 94.0))


func _win(count: int) -> void:
	_progress.reset()
	for i: int in range(count):
		_progress.record_win(_levels[i], 1 + (i * 2 + 2) % 3)


## Largest difference between two pictures of the screen inside a rectangle of the map, from 0 to 1.
## What of the rectangle lies beyond the edge of the screen is left out.
func _difference(one: Image, other: Image, area: Rect2, map: Node) -> float:
	var on_screen: Rect2 = map.el_stage.get_global_transform() * area
	var share: Vector2 = Vector2(one.get_size()) / root.get_visible_rect().size
	var from: Vector2i = Vector2i((on_screen.position * share).ceil()).max(Vector2i.ZERO)
	var to: Vector2i = Vector2i((on_screen.end * share).floor()).min(one.get_size()).min(other.get_size())
	var largest: float = 0.0
	for y: int in range(from.y, to.y):
		for x: int in range(from.x, to.x):
			var a: Color = one.get_pixel(x, y)
			var b: Color = other.get_pixel(x, y)
			largest = maxf(largest, maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))))
	return largest


## Gives the window another size and waits until pictures of it have that size too, which takes a while on a busy
## computer. Gives up after three seconds, as a window can be larger than the screen allows.
func _resize(size: Vector2i) -> void:
	root.size = size
	var since: int = Time.get_ticks_msec()
	var steady: int = 0
	while steady < 8 and Time.get_ticks_msec() - since < 3000:
		var picture: Image = await _look()
		steady = steady + 1 if picture == null or picture.get_size() == size else 0


func _look() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


## The tests of a file, one after the other.
func _test() -> void:
	pass


func _run() -> void:
	_progress = root.get_node("Progress")
	_config = root.get_node("Config")
	_levels.assign(root.get_node("GameData").LEVELS)
	_config.set_language("pt_BR")
	await _test()
	print("PLAYTEST MAP RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
