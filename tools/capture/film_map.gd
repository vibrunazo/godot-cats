extends SceneTree

## Films a part of the level map with a still camera, to see its water, smoke and other small movements. Run it through
## film_map.py, which fixes the frame rate and makes a video of the pictures.
##
##     godot --path . --fixed-fps 30 -s res://tools/capture/film_map.gd -- area=<x,y,width,height> frames=<number> out=<folder> [birds] [follow]

const WIDTH: float = 960.0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(50.0, true, false, true).timeout.connect(func() -> void: quit(1))
	var area: Rect2 = Rect2(0.0, 0.0, 1935.0, 1290.0)
	var frames: int = 150
	var out: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("area="):
			var numbers: PackedFloat64Array = argument.trim_prefix("area=").split_floats(",")
			area = Rect2(numbers[0], numbers[1], numbers[2], numbers[3])
		elif argument.begins_with("frames="):
			frames = argument.trim_prefix("frames=").to_int()
		elif argument.begins_with("out="):
			out = argument.trim_prefix("out=")
	var follow: bool = "follow" in OS.get_cmdline_user_args()
	var birds: bool = follow or "birds" in OS.get_cmdline_user_args()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	# Videos need even sizes.
	root.size = Vector2i(int(WIDTH), roundi(WIDTH * area.size.y / area.size.x / 2.0) * 2)
	var map: Control = (load("res://scenes/UI/LevelMap.tscn") as PackedScene).instantiate()
	root.add_child(map)
	for path: String in ["BackButton", "Total", "UnlockButton"]:
		(map.get_node(path) as CanvasItem).hide()
	root.get_node("BuildStamp").set("visible", false)
	map.call("open")
	var stage: Control = map.get("el_stage")
	stage.scale = Vector2.ONE * WIDTH / area.size.x
	stage.position = -area.position * stage.scale.x
	if birds:
		map.get("el_birds").call("launch")
	if follow:
		# The way in from beyond the edge would only show the edge.
		map.get("el_birds").set("flown", 420.0)
	for frame: int in range(frames):
		if follow:
			var flock: Array = map.get("el_birds").get("flock")
			if flock.is_empty():
				break
			var middle: Vector2 = (flock[0].body.position as Vector2) - area.size / 2.0
			stage.position = -middle.clamp(Vector2.ZERO, Vector2(1935.0, 1290.0) - area.size) * stage.scale.x
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [out, frame], 0.93)
	quit(0)
