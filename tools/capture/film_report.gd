extends SceneTree

## Films the report after a battle. Run it through film_report.py, which fixes the frame rate and makes the video.
##
##     godot --path . --fixed-fps 30 -s res://tools/capture/film_report.gd -- level=<number> stars=<0 to 3> thief=<kind> lang=<language> frames=<number> out=<folder>


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(55.0, true, false, true).timeout.connect(func() -> void: quit(1))
	var given: Dictionary[String, String] = {"level": "1", "stars": "3", "thief": "regular", "lang": "en", "frames": "210", "out": ""}
	for argument: String in OS.get_cmdline_user_args():
		given[argument.get_slice("=", 0)] = argument.get_slice("=", 1)
	TranslationServer.set_locale(given["lang"])
	root.size = Vector2i(1248, 576)
	var battle: Node = (load("res://scenes/maps/Map%02d.tscn" % given["level"].to_int()) as PackedScene).instantiate()
	root.add_child(battle)
	current_scene = battle
	root.get_node("BuildStamp").set("visible", false)
	await process_frame
	var stars: int = given["stars"].to_int()
	var report: Node = battle.get("el_report")
	var level: String = battle.call("get_level_name")
	var most: float = battle.get("max_life")
	if stars > 0:
		var share: float = 1.0 if stars == 3 else [0.3, 0.7][stars - 1]
		report.call("show_won", level, stars, most * share, most, root.get_node("GameData").call("get_next_cat", level))
	else:
		report.call("show_lost", level, 0.83, given["thief"], battle.get("available_cats"))
	for frame: int in range(given["frames"].to_int()):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [given["out"], frame], 0.92)
	quit(0)
