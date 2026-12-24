extends SceneTree
## Checks that no signal connection gets lost when the game is exported.
##
## The export packs every scene again. A connection to a node inside an instanced
## scene that is not marked "Editable Children" works in the project, but the
## packing drops it without a warning, so a button can work here and be dead in the
## APK. This packs every scene the same way and compares the connections.
## A lost one is fixed by giving the instanced scene its own signal to connect to.

func _init() -> void:
	call_deferred("_run")


## Lists the scene files below a folder.
func _scenes(folder: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() == "tscn":
			found.append(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		if not child.begins_with("."):
			found.append_array(_scenes(folder.path_join(child)))
	return found


## Describes each connection saved in a scene as one line of text.
func _connections(scene: PackedScene) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	var state: SceneState = scene.get_state()
	for i: int in state.get_connection_count():
		lines.append("%s.%s -> %s.%s" % [
			str(state.get_connection_source(i)).trim_prefix("./"), state.get_connection_signal(i),
			str(state.get_connection_target(i)).trim_prefix("./"), state.get_connection_method(i)])
	return lines


func _run() -> void:
	create_timer(50.0, true, false, true).timeout.connect(func() -> void: quit(1))
	var lost: int = 0
	var checked: int = 0
	var paths: PackedStringArray = _scenes("res://scenes")
	for path: String in paths:
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			print("PLAYTEST CONNECTIONS FAIL: %s does not load" % path)
			quit(1)
			return
		var before: PackedStringArray = _connections(scene)
		checked += before.size()
		var node: Node = scene.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
		var again: PackedScene = PackedScene.new()
		var packed: Error = again.pack(node)
		node.free()
		if packed != OK:
			print("PLAYTEST CONNECTIONS FAIL: %s does not pack" % path)
			quit(1)
			return
		var after: PackedStringArray = _connections(again)
		var missing: int = 0
		for line: String in before:
			if not after.has(line):
				missing += 1
				print("PLAYTEST CONNECTIONS FAIL: %s loses %s" % [path, line])
		lost += missing
		if missing == 0 and not before.is_empty():
			print("PLAYTEST CONNECTIONS ok: %s keeps its %d connections" % [path.get_file(), before.size()])
	var passed: bool = lost == 0 and checked > 0
	print("PLAYTEST CONNECTIONS RESULT: %s" % ("PASS" if passed else "FAIL (%d of %d lost)" % [lost, checked]))
	quit(0 if passed else 1)
