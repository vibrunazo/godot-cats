extends Node

## What the player has reached: the best stars of every level, saved after each win.
## Levels unlock one after another, in the order of `GameData.LEVELS`.

## Stars a level can give.
const MAX_STARS: int = 3
## Share of the cheese that has to be left for the second and the third star. Any win gives the first.
const STAR_SHARES: Array[float] = [0.5, 0.9]
const SAVE_VERSION: int = 1

## Where progress is saved. Empty keeps it in memory.
var save_path: String = "user://progress.cfg"

var _stars: Dictionary[String, int] = {}


func _ready() -> void:
	if SaveFile.is_test_run():
		save_path = ""
	load_progress()


func load_progress() -> void:
	_stars.clear()
	var file: ConfigFile = SaveFile.read(save_path)
	for level: String in GameData.LEVELS:
		var stars: int = clampi(int(file.get_value("stars", level, 0)), 0, MAX_STARS)
		if stars > 0:
			_stars[level] = stars


func save_progress() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("save", "version", SAVE_VERSION)
	for level: String in _stars:
		file.set_value("stars", level, _stars[level])
	SaveFile.write(save_path, file)


## Returns the stars for winning with `life` of `max_life` cheese left.
func rate(life: float, max_life: float) -> int:
	if life <= 0.0 or max_life <= 0.0:
		return 0
	var stars: int = 1
	for share: float in STAR_SHARES:
		if life / max_life >= share:
			stars += 1
	return stars


## Remembers a win. A worse result than before changes nothing.
func record_win(level: String, stars: int) -> void:
	if not GameData.LEVELS.has(level) or stars <= get_stars(level):
		return
	_stars[level] = mini(stars, MAX_STARS)
	save_progress()


## Returns the best stars of a level, 0 if it was never won.
func get_stars(level: String) -> int:
	return _stars.get(level, 0)


## Returns the best stars of all levels together.
func get_total_stars() -> int:
	var total: int = 0
	for level: String in _stars:
		total += _stars[level]
	return total


## The first level is always open, the others once the level before is won.
func is_unlocked(level: String) -> bool:
	var number: int = GameData.LEVELS.find(level)
	if number < 0:
		return false
	if number == 0 or get_stars(level) > 0 or (Config.unlock_all and OS.is_debug_build()):
		return true
	return get_stars(GameData.LEVELS[number - 1]) > 0


## Returns the level to go on with: the first one not won yet, or the last one when all are.
func get_current_level() -> String:
	for level: String in GameData.LEVELS:
		if get_stars(level) == 0:
			return level
	return GameData.LEVELS[-1]


## Forgets every star.
func reset() -> void:
	_stars.clear()
	save_progress()
