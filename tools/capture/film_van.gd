extends SceneTree

## Films the van on the level map close up, driving to the level after `won` won ones, or from level `from` to level `to`
## as after a tap. Run it through film_van.py, which fixes the frame rate and makes a video of the pictures.
##
##     godot --path . --fixed-fps 30 -s res://tools/capture/film_van.gd -- won=<number> out=<folder>
##     godot --path . --fixed-fps 30 -s res://tools/capture/film_van.gd -- from=<level> to=<level> out=<folder>

const ZOOM: float = 2.4

var _won: int = 2
var _from: int = 0
var _to: int = 0
var _out: String = ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(50.0, true, false, true).timeout.connect(func() -> void: quit(1))
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("won="):
			_won = argument.trim_prefix("won=").to_int()
		elif argument.begins_with("from="):
			_from = argument.trim_prefix("from=").to_int()
		elif argument.begins_with("to="):
			_to = argument.trim_prefix("to=").to_int()
		elif argument.begins_with("out="):
			_out = argument.trim_prefix("out=")
	root.size = Vector2i(960, 540)
	if _to > 0:
		_won = maxi(_from, _to)
	var progress: Node = root.get_node("Progress")
	var levels: Array = root.get_node("GameData").get("LEVELS")
	for i: int in range(_won):
		progress.call("record_win", levels[i], 1 + i % 3)
	var script: Script = load("res://scenes/UI/LevelMap.gd")
	script.set("van_level", levels[(_from if _to > 0 else _won) - 1])
	script.set("newest_level", progress.call("get_current_level") if _to > 0 else levels[_won - 1])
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
		if _to > 0:
			if frame == 15:
				map.call("travel", levels[_to - 1])
			# The level starts now.
			if frame > 15 and (map.get("chosen") as String).is_empty():
				break
			continue
		after += 1 if (map.get("arriving") as String).is_empty() else 0
		if after > 75:
			break
	quit(0)
