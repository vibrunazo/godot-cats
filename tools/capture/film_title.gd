extends SceneTree

## Films the title, with every fighter threatening the enemy in turn. Run it through film_title.py, which fixes the frame
## rate and makes the video.
##
##     godot --path . --fixed-fps 30 -s res://tools/capture/film_title.gd -- size=<width>x<height> frames=<number> out=<folder>


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(105.0, true, false, true).timeout.connect(func() -> void: quit(1))
	var given: Dictionary[String, String] = {"size": "1248x576", "frames": "210", "out": "", "song": ""}
	for argument: String in OS.get_cmdline_user_args():
		given[argument.get_slice("=", 0)] = argument.get_slice("=", 1)
	TranslationServer.set_locale("en")
	root.size = Vector2i(given["size"].get_slice("x", 0).to_int(), given["size"].get_slice("x", 1).to_int())
	var title: Node = (load("res://scenes/maps/MainScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	current_scene = title
	root.get_node("BuildStamp").set("visible", false)
	var painting: Node = title.find_children("*", "TitlePainting", true, false)[0]
	if given["song"] != "":
		# Godot's movie writer takes the pictures and the sound, and `--quit-after` ends it.
		await painting.struck
		await process_frame
		if given["song"].to_float() > 0.0:
			(title.get_node("AudioTitle") as AudioStreamPlayer).seek(given["song"].to_float())
		return
	var fighters: Array[Node] = []
	fighters.append_array(painting.get("cats"))
	fighters.append_array(painting.get("mice"))
	for frame: int in range(given["frames"].to_int()):
		# A cat and a mouse at a time, after the first lightning, which waits until the title has faded in.
		if frame >= 100 and frame % 40 == 20:
			var pair: int = (frame / 40 - 2) % 3
			painting.call("threaten", fighters[pair])
			painting.call("threaten", fighters[pair + 3])
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%03d.jpg" % [given["out"], frame], 0.92)
	quit(0)
