extends Node2D

class_name MainScene

## The title and the level map behind it.

const SCENE: String = "res://scenes/maps/MainScene.tscn"

## The next time this scene opens, it shows the map instead of the title.
static var starts_on_map: bool = false

@onready var el_mainmenu: MainMenu = $"%MainMenu"
@onready var el_options: OptionsMenu = $CanvasLayer/OptionsMenu
@onready var el_map: LevelMap = $CanvasLayer/LevelMap
@onready var el_painting: TitlePainting = $CanvasLayer/Painting
enum State {START, MAP}
var state: int = State.START

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Global.reset_volume()
#	el_mainmenu.set_focus()
	if starts_on_map:
		starts_on_map = false
		_show_map()
		# Only the end of the fade is left, so the map is there at once.
		$Anim.advance($Anim.current_animation_length)
	else:
		reset_focus()


## Leaves a battle for the level map.
static func open_map(tree: SceneTree) -> void:
	starts_on_map = true
	tree.change_scene_to_file(SCENE)


func _unhandled_input(event: InputEvent) -> void:
	# On the title, the back button of a phone leaves the game. Escape does not.
	if state == State.START and event is InputEventAction and event.is_action_pressed("ui_cancel"):
		get_tree().quit()
	if state == State.START and event.is_action_pressed("ui_accept") and get_viewport().gui_get_focus_owner() == null:
		el_mainmenu.set_focus()

func _on_MainMenu_play_pressed() -> void:
	_show_map()

func _on_MainMenu_settings_pressed() -> void:
	el_mainmenu.hide()
	el_options.open()

func _on_OptionsMenu_closed() -> void:
	el_mainmenu.show()
	(el_mainmenu.get_node("Buttons/SettingsButton") as Button).grab_focus()

func _show_map() -> void:
	$Anim.play("out")
	state = State.MAP
	el_painting.calm = true
	el_map.show()
	el_map.open()

func _on_LevelMap_back_pressed() -> void:
	$Anim.play_backwards("out")
	state = State.START
	el_painting.calm = false
	_show_title(true)
	el_mainmenu.set_focus()

## The lightning brings in the title.
func _on_Painting_struck(power: float) -> void:
	el_mainmenu.strike_title(power)

func _on_Anim_animation_finished(_anim_name: StringName) -> void:
	_show_title(state == State.START)
	el_map.visible = state == State.MAP

## Hides the title behind the map, so its buttons can be neither clicked nor focused and the painting costs nothing.
func _show_title(shown: bool) -> void:
	el_mainmenu.visible = shown
	el_painting.visible = shown

func reset_focus() -> void:
	await get_tree().create_timer(0.3).timeout
	var focus: Control = el_mainmenu.get_viewport().gui_get_focus_owner()
	if focus == null:
		el_mainmenu.set_focus()
	else:
		print('focus is already on %s' % focus)
	focus = el_mainmenu.get_viewport().gui_get_focus_owner()
