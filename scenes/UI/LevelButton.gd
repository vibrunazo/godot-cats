extends Button

class_name LevelButton

## A level in the level list, with its stars or a padlock. Its node name is the level's scene name.

@onready var el_stars: StarRow = $StarRow
@onready var el_lock: TextureRect = $Lock


## Shows the player's progress on this level.
func refresh() -> void:
	var level: String = String(name)
	var open: bool = Progress.is_unlocked(level)
	text = tr("levelmenu_level").format([GameData.LEVELS.find(level) + 1])
	disabled = not open
	# A locked level is skipped by the arrow keys too, since a focused level counts as chosen.
	focus_mode = Control.FOCUS_ALL if open else Control.FOCUS_NONE
	el_stars.visible = open
	el_stars.show_stars(Progress.get_stars(level))
	el_lock.visible = not open


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh()
