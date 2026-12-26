extends Node2D

class_name MainScene

## The title and the level map behind it.

const SCENE: String = "res://scenes/maps/MainScene.tscn"

## The next time this scene opens, it shows the map instead of the title.
static var starts_on_map: bool = false

@onready var el_mainmenu: MainMenu = $"%MainMenu"
@onready var el_lang: OptionButton = $"%LangOption"
@onready var el_map: LevelMap = $CanvasLayer/LevelMap
@onready var el_painting: TitlePainting = $CanvasLayer/Painting
enum State {START, MAP}
var state: int = State.START

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Global.reset_volume()
#	el_mainmenu.set_focus()
	ini_lang_options()
	update_lang_from_locale()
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


func ini_lang_options() -> void:
	el_lang.clear()
	el_lang.add_item("en", 0)
	el_lang.set_item_icon(0, preload("res://assets/us.png"))
	el_lang.add_item("pt_BR", 1)
	el_lang.set_item_icon(1, preload("res://assets/brazil.png"))


func update_lang_from_locale() -> void:
	if el_lang.item_count < 2:
		return
	if !DisplayServer.has_feature(DisplayServer.FEATURE_TOUCHSCREEN):
		# no touch, I'm on PC
		el_lang.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	if TranslationServer.get_locale().begins_with("en"):
		el_lang.select(0)
	else:
		el_lang.select(1)
		
func _unhandled_input(event: InputEvent) -> void:
	if state == State.START and event.is_action_pressed("ui_accept") and get_viewport().gui_get_focus_owner() == null:
		el_mainmenu.set_focus()

func _on_MainMenu_play_pressed() -> void:
	_show_map()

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
	el_lang.visible = shown

func reset_focus() -> void:
	await get_tree().create_timer(0.3).timeout
	var focus: Control = el_mainmenu.get_viewport().gui_get_focus_owner()
	if focus == null:
		el_mainmenu.set_focus()
	else:
		print('focus is already on %s' % focus)
	focus = el_mainmenu.get_viewport().gui_get_focus_owner()

func _on_LangOption_item_selected(index: int) -> void:
	Config.set_language("en" if index == 0 else "pt_BR")
