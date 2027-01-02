extends SceneTree
## Takes pictures of the title for the page on which lightning is marked in its song: as it is (rest.jpg), and at the peak
## of a strong (big.jpg) and of a weak strike (small.jpg). They go to captures/marks/.
##
##     godot --path . --fixed-fps 60 -s res://tools/capture/strike_pictures.gd


func _init() -> void:
	call_deferred("_run")


func _shoot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_jpg("res://captures/marks/%s.jpg" % file, 0.86)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/marks"))
	create_timer(40.0, true, false, true).timeout.connect(func() -> void: quit(1))
	TranslationServer.set_locale("en")
	root.size = Vector2i(1248, 576)
	var title: Node = (load("res://scenes/maps/MainScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	current_scene = title
	root.get_node("BuildStamp").set("visible", false)
	(title.get_node("CanvasLayer/MainMenu/Buttons") as Control).hide()
	(title.get_node("AnimPainting") as AnimationPlayer).stop()
	var painting: Node = title.get_node("CanvasLayer/Painting")
	await painting.struck
	await create_timer(1.6).timeout
	painting.set("song", null)
	painting.set("calm", true)
	await create_timer(1.6).timeout
	await _shoot("rest")
	for strong: bool in [true, false]:
		painting.call("strike", painting.get("el_bolt_main") if strong else painting.get("el_bolt_right"), 1.0 if strong else 0.7)
		for frame: int in range(3):
			await process_frame
		await _shoot("big" if strong else "small")
		await create_timer(1.5).timeout
	quit(0)
