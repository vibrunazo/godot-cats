extends Node

## Settings the player can change, saved in a file of their own so that starting over keeps them.

## Sound groups that follow each volume. `game` stays out of it, since it fades with the pause menu.
const MUSIC_BUSES: Array[StringName] = [&"music", &"jingles"]
const SOUND_BUSES: Array[StringName] = [&"sfx", &"ui"]

## Where the settings are saved. Empty keeps them in memory.
var save_path: String = "user://settings.cfg"
## Whether clicking an action shows a confirm dialog first. If false, the action applies as soon as it is clicked.
var confirm: bool = true
## Chosen language, such as `pt_BR`. Empty follows the device.
var language: String = ""
## Volume of the music and of all other sounds, from 0 to 1. At 1 they are as loud as they were mixed.
var music_volume: float = 1.0
var sound_volume: float = 1.0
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
	music_volume = clampf(float(file.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sound_volume = clampf(float(file.get_value("audio", "sound", sound_volume)), 0.0, 1.0)
	unlock_all = bool(file.get_value("test", "unlock_all", unlock_all))
	if not language.is_empty():
		TranslationServer.set_locale(language)
	_apply_volume(MUSIC_BUSES, music_volume)
	_apply_volume(SOUND_BUSES, sound_volume)


func save_settings() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("game", "confirm", confirm)
	file.set_value("game", "language", language)
	file.set_value("audio", "music", music_volume)
	file.set_value("audio", "sound", sound_volume)
	file.set_value("test", "unlock_all", unlock_all)
	SaveFile.write(save_path, file)


## Sets the volume of the music, from 0 to 1. `save_settings()` remembers it, which would be too often while a slider moves.
func set_music_volume(share: float) -> void:
	music_volume = clampf(share, 0.0, 1.0)
	_apply_volume(MUSIC_BUSES, music_volume)


## Sets the volume of everything but the music, from 0 to 1.
func set_sound_volume(share: float) -> void:
	sound_volume = clampf(share, 0.0, 1.0)
	_apply_volume(SOUND_BUSES, sound_volume)


## Squared, since half as loud to the ear is about a quarter of the strength.
func _apply_volume(buses: Array[StringName], share: float) -> void:
	for bus: StringName in buses:
		var index: int = AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_linear(index, share * share)
		AudioServer.set_bus_mute(index, share <= 0.0)


## Returns the language the game is shown in, one of those it has texts for.
func get_language() -> String:
	return "pt_BR" if TranslationServer.get_locale().begins_with("pt") else "en"


## Changes the language of the game and remembers it.
func set_language(locale: String) -> void:
	language = locale
	TranslationServer.set_locale(locale)
	save_settings()


## Opens or locks every level for testing.
func set_unlock_all(open: bool) -> void:
	unlock_all = open
	save_settings()
