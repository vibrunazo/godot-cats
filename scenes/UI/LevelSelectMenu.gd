extends Control

class_name LevelSelectMenu

## The list of levels with the player's stars. Levels that are still locked cannot be chosen.

const LEVEL_BUTTON: PackedScene = preload("res://scenes/UI/LevelButton.tscn")

## Scene name of the chosen level.
var selected: String = ""

@onready var el_list: VBoxContainer = $VBox/ScrollContainer/VBoxContainer
@onready var el_scroll: ScrollContainer = $VBox/ScrollContainer
@onready var el_unlock: Button = $UnlockButton


func _ready() -> void:
	for level: String in GameData.LEVELS:
		var button: LevelButton = LEVEL_BUTTON.instantiate()
		button.name = level
		el_list.add_child(button)
		button.pressed.connect(_choose.bind(level))
		button.button_down.connect(_choose.bind(level))
		button.focus_entered.connect(_choose.bind(level))
	el_unlock.visible = OS.is_debug_build()
	visibility_changed.connect(_show_selected)
	refresh()


## Returns the button of a level.
func get_button(level: String) -> LevelButton:
	return el_list.get_node(level) as LevelButton


## Updates every level's stars and locks.
func refresh() -> void:
	for level: String in GameData.LEVELS:
		get_button(level).refresh()
	el_unlock.text = "levelmenu_lock" if Config.unlock_all else "levelmenu_unlock"


## Opens the list on the level the player has reached.
func open() -> void:
	refresh()
	get_button(Progress.get_current_level()).grab_focus()


## Starts the chosen level.
func play_selected() -> void:
	if Progress.is_unlocked(selected):
		get_tree().change_scene_to_file("res://scenes/maps/%s.tscn" % selected)


func _choose(level: String) -> void:
	selected = level


## Scrolls to the chosen level, which only works once the list is on screen.
func _show_selected() -> void:
	if not is_visible_in_tree() or selected.is_empty():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	el_scroll.ensure_control_visible(get_button(selected))


func _on_UnlockButton_pressed() -> void:
	Config.set_unlock_all(not Config.unlock_all)
	refresh()
	if not Progress.is_unlocked(selected):
		get_button(Progress.get_current_level()).grab_focus()
