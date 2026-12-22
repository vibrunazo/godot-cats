extends SceneTree

## Gameplay test harness (not shipped): follows the levels from the first to the last and checks that each one offers
## the cats of the level before it plus one, in the order of the build bar, and that no level sends a mouse
## before the cat made to answer it. Cat and mouse numbers are left out, since they change with balance.

const FIRST_LEVEL: String = "Map01"
const MENU: String = "MainScene"
## Mice that need a particular cat, or that no earlier cat handles well.
const ANSWERS: Dictionary = {
	"armor": "Cat7",
	"kangaroo": "Cat5",
	"burrow": "Cat4",
	"prankster": "Cat8",
}

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(20.0, true, false, true).timeout
	print("PLAYTEST UNLOCKS TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST UNLOCKS ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST UNLOCKS FAIL: ", label)


## Returns the names of the shown build buttons, read like a book: left to right, then down.
func _shown_cats(map: Node2D) -> Array[String]:
	var shown: Array[Node] = map.action_buttons.filter(func(b: Node) -> bool: return (b as Control).is_visible_in_tree())
	shown.sort_custom(func(a: Control, b: Control) -> bool:
		var from: Vector2 = a.global_position
		var to: Vector2 = b.global_position
		return from.x < to.x if absf(from.y - to.y) < a.size.y * 0.5 else from.y < to.y)
	var names: Array[String] = []
	for b: Node in shown:
		names.append(String(b.name))
	return names


## Returns the kinds of mice in a level's waves, with "armor" for any that wear scales.
func _kinds(map: Node2D) -> Array[String]:
	var kinds: Array[String] = []
	for wave: Dictionary in map.wave_list:
		var found: Array[String] = [str(wave.get("type", "regular"))]
		if int(wave.get("armor", 0)) > 0:
			found.append("armor")
		for kind: String in found:
			if !kinds.has(kind):
				kinds.append(kind)
	return kinds


func _run() -> void:
	var game_data: Node = root.get_node("GameData")
	var level: String = FIRST_LEVEL
	var before: Array[String] = []
	var met: Array[String] = []
	var visited: Array[String] = []
	while level != MENU and !visited.has(level):
		visited.append(level)
		var map: Node2D = (load("res://scenes/maps/%s.tscn" % level) as PackedScene).instantiate() as Node2D
		root.add_child(map)
		current_scene = map
		for i: int in range(3):
			await process_frame
		var cats: Array[String] = map.available_cats
		if before.is_empty():
			_check(cats.size() == 2, "%s starts with two cats" % level)
		elif before.size() < game_data.cat_data.size():
			_check(cats.size() == before.size() + 1, "%s unlocks one cat" % level)
			_check(map.coins >= game_data.cat_data[cats[-1]]["cost"], "%s starts with enough coins for it" % level)
		else:
			_check(cats.size() == before.size(), "%s keeps every cat" % level)
		_check(cats.slice(0, before.size()) == before, "%s keeps the cats of the level before" % level)
		_check(_shown_cats(map) == cats, "%s shows them in the build bar in that order" % level)
		_check(map.spawn_max > 0 and map.total_worth > map.life, "%s has enough mice to be lost" % level)
		for kind: String in _kinds(map):
			if ANSWERS.has(kind):
				_check(cats.has(ANSWERS[kind]), "%s has %s mice and offers %s" % [level, kind, ANSWERS[kind]])
			if !met.has(kind):
				met.append(kind)
		before = cats.duplicate()
		level = map.next_map
		current_scene = null
		map.free()
	_check(level == MENU, "the last level leads back to the menu")
	_check(before.size() == game_data.cat_data.size(), "every cat is unlocked by the end")
	for kind: String in game_data.mouse_scenes:
		_check(met.has(kind), "%s mice appear in some level" % kind)
	paused = false
	print("PLAYTEST UNLOCKS RESULT: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(0 if _failures == 0 else 1)
