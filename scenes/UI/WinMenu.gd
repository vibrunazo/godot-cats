extends PauseMenu

class_name WinMenu

## The menu after winning a level. Counts up the stars the level was won with.

## Stars of this win.
var stars: int = 0

@onready var el_stars: StarRow = $HBoxContainer/StarRow


func slow_pause() -> void:
	el_stars.show_stars(0)
	await super()
	el_stars.count_up(stars)
