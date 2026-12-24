class_name SaveFile

## Reads and writes the small files in `user://` that remember progress and settings.


## True while a tool or a playtest runs the game with its own main loop (`godot -s script.gd`). Those keep everything
## in memory, so a test never changes what the player has reached.
static func is_test_run() -> bool:
	return Engine.get_main_loop().get_script() != null


## Returns the content of a file, or an empty one when it is missing or damaged.
static func read(path: String) -> ConfigFile:
	var file: ConfigFile = ConfigFile.new()
	if path.is_empty() or not FileAccess.file_exists(path):
		return file
	if file.load(path) != OK:
		push_warning("%s could not be read, starting over" % path)
		return ConfigFile.new()
	return file


## Writes a file in two steps, so a game closed in the middle of saving keeps the old one. An empty path writes nothing.
static func write(path: String, file: ConfigFile) -> void:
	if path.is_empty():
		return
	var draft: String = path + ".new"
	var result: Error = file.save(draft)
	if result == OK:
		result = DirAccess.rename_absolute(draft, path)
	if result != OK:
		push_error("%s could not be saved (error %d)" % [path, result])
