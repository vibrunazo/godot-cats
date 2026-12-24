extends Node2D

@onready var el_mainmenu: MainMenu = $"%MainMenu"
@onready var el_lang: OptionButton = $"%LangOption"
@onready var el_levels: LevelSelectMenu = $CanvasLayer/LevelSelectMenu
@onready var el_painting: TitlePainting = $CanvasLayer/Painting
enum State {START, LEVEL_SELECT}
var state: int = State.START

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Global.reset_volume()
#	el_mainmenu.set_focus()
	ini_lang_options()
	update_lang_from_locale()
	reset_focus()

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
	if event.is_action_pressed("ui_accept") and state == State.LEVEL_SELECT:
		var focus: Control = el_mainmenu.get_viewport().gui_get_focus_owner()
		if focus and focus.is_in_group('level'):
			el_levels.play_selected()
	elif event.is_action_pressed("ui_accept") and !el_mainmenu.get_viewport().gui_get_focus_owner():
		el_mainmenu.set_focus()

func _on_MainMenu_play_pressed() -> void:
	$Anim.play("out")
	state = State.LEVEL_SELECT
	el_painting.calm = true
	el_levels.open()

func _on_PlayLevelButton_pressed() -> void:
	el_levels.play_selected()

func _on_LevelBackButton_pressed() -> void:
	$Anim.play_backwards("out")
	state = State.START
	el_painting.calm = false
	el_mainmenu.visible = true
	el_mainmenu.set_focus()

## The lightning brings in the title.
func _on_Painting_struck(power: float) -> void:
	el_mainmenu.strike_title(power)

## Hides the title behind the level list, so its faded buttons can be neither clicked nor focused.
func _on_Anim_animation_finished(_anim_name: StringName) -> void:
	el_mainmenu.visible = state == State.START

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
