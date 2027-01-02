extends SceneTree

## Shows a level with another picture as its ground, and cats and mice standing on it, for comparing grounds and for seeing
## whether everybody stands out. Started by `show_ground.py`. Every picture gets the same battle, stopped at the same moment.
##   -- level=Map01 ground=<picture or "none"> size=2496x1152 output=<png> cats=Cat1@2,2;... mice=regular@300;...

func _init() -> void:
	create_timer(40.0, true, false, true).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _run() -> void:
	var args: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0)] = arg.substr(arg.find("=") + 1)
	var size: PackedStringArray = str(args["size"]).split("x")
	root.size = Vector2i(int(size[0]), int(size[1]))
	seed(1)
	var map: Node2D = (load("res://scenes/maps/%s.tscn" % args["level"]) as PackedScene).instantiate() as Node2D
	root.add_child(map)
	current_scene = map
	await process_frame
	map.add_coins(9999)
	if args["ground"] != "none":
		var picture: Image = Image.load_from_file(args["ground"])
		picture.generate_mipmaps()
		map.get_node("Ground").texture = ImageTexture.create_from_image(picture)
		map.call("_show_ground")
		# The road and the blades that belong to the picture, or those of the meadow.
		var kit: String = "res://assets/ground/%s.tres" % str(args["ground"]).get_file().get_basename()
		map.get_node("Road").set("kit", load(kit if ResourceLoader.exists(kit) else "res://assets/ground/meadow.tres"))
	for order: String in str(args["cats"]).split(";", false):
		var cell: PackedStringArray = order.get_slice("@", 1).split(",")
		map.action_pressed(order.get_slice("@", 0), null)
		map.cat_building.global_position = Vector2(int(cell[0]) * 128 + 64, int(cell[1]) * 128 + 64)
		map.action_released(order.get_slice("@", 0), null)
	for order: String in str(args["mice"]).split(";", false):
		var before: Array[Node] = map.el_path.get_children()
		map.spawn_new_mouse(60.0, 60.0, order.get_slice("@", 0), int(order.get_slice("@", 2)) if order.count("@") > 1 else 0)
		for mouse: Node in map.el_path.get_children():
			if mouse not in before and mouse.has_method("place_at"):
				mouse.call("place_at", float(order.get_slice("@", 1)))
	await create_timer(0.12).timeout
	paused = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args["output"])
	print("SHOWN ", args["output"], " cats ", map.get_cats().size(), " mice ", map.el_path.get_child_count())
	quit(0)
