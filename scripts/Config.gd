extends Node

## Settings the player can change, saved in a file of their own so that starting over keeps them.

## Where the settings are saved. Empty keeps them in memory.
var save_path: String = "user://settings.cfg"
## Whether clicking an action shows a confirm dialog first. If false, the action applies as soon as it is clicked.
var confirm: bool = true
## Chosen language, such as `pt_BR`. Empty follows the device.
var language: String = ""
## Opens every level, for trying them out. Only test builds offer it, see `Progress.is_unlocked()`.
var unlock_all: bool = false


func _ready() -> void:
	if SaveFile.is_test_run():
		save_path = ""
	load_settings()
	print('config ready')


func load_settings() -> void:
	var file: ConfigFile = SaveFile.read(save_path)
	confirm = bool(file.get_value("game", "confirm", confirm))
	language = str(file.get_value("game", "language", language))
	unlock_all = bool(file.get_value("test", "unlock_all", unlock_all))
	if not language.is_empty():
		TranslationServer.set_locale(language)


func save_settings() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("game", "confirm", confirm)
	file.set_value("game", "language", language)
	file.set_value("test", "unlock_all", unlock_all)
	SaveFile.write(save_path, file)


## Changes the language of the game and remembers it.
func set_language(locale: String) -> void:
	language = locale
	TranslationServer.set_locale(locale)
	save_settings()


## Opens or locks every level for testing.
func set_unlock_all(open: bool) -> void:
	unlock_all = open
	save_settings()
