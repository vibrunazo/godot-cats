extends SceneTree

## Films the van on the level map close up, driving to the level after `won` won ones. Run it through film_van.py, which
## fixes the frame rate and makes a video of the pictures.
##
##     godot --path . --fixed-fps 30 -s res://tools/capture/film_van.gd -- won=<number> out=<folder>

const ZOOM: float = 2.4

var _won: int = 2
var _out: String = ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(50.0, true, false, true).timeout.connect(func() -> void: quit(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("won="):
			_won = argument.trim_prefix("won=").to_int()
		elif argument.begins_with("out="):
			_out = argument.trim_prefix("out=")
	root.size = Vector2i(960, 540)
	var progress: Node = root.get_node("Progress")
	var levels: Array = root.get_node("GameData").get("LEVELS")
	for i: int in range(_won):
		progress.call("record_win", levels[i], 1 + i % 3)
	(load("res://scenes/UI/LevelMap.gd") as Script).set("van_level", levels[_won - 1])
	var map: Control = (load("res://scenes/UI/LevelMap.tscn") as PackedScene).instantiate()
	root.add_child(map)
	for path: String in ["BackButton", "Total", "UnlockButton"]:
		(map.get_node(path) as CanvasItem).hide()
	root.get_node("BuildStamp").set("visible", false)
	map.call("open")
	var van: Node2D = map.get("el_van")
	var stage: Control = map.get("el_stage")
	stage.scale = Vector2.ONE * ZOOM
	var after: int = 0
	for frame: int in range(240):
		# The camera follows more slowly than the van, so its bounce can be seen.
		var goal: Vector2 = root.get_visible_rect().size / 2.0 - (van.position - Vector2(0.0, 25.0)) * ZOOM
		stage.position = goal if frame == 0 else stage.position.lerp(goal, 0.25)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [_out, frame], 0.93)
		after += 1 if (map.get("arriving") as String).is_empty() else 0
		if after > 75:
			break
	quit(0)
