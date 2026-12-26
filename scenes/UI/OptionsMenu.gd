class_name OptionsMenu
extends Control

## The options, on a clipboard: how loud music and sounds are, the language, whether upgrades ask first, the credits and
## starting over. The title and the pause menu open it. `Config` applies and saves what is chosen here.
## The art comes from tools/affinity/options.js.

## The player is done. Scenes that use this menu connect to this signal, since the export drops connections made
## straight to a button inside an instanced scene.
signal closed

enum Page {OPTIONS, CREDITS, START_OVER}

const TITLES: Dictionary[Page, String] = {
	Page.OPTIONS: "options_title",
	Page.CREDITS: "options_credits",
	Page.START_OVER: "options_ask",
}
## Languages with their buttons.
const LANGUAGES: Dictionary[String, String] = {"en": "English", "pt_BR": "Portuguese"}
## Seconds a paused battle's music is heard after its slider moved.
const PREVIEW_TIME: float = 1.6
## Pixels the credits move with a press of an arrow key.
const SCROLL_STEP: int = 70

## Whether this menu belongs to a paused battle. Its music is faded out, so it comes back while the slider moves, and
## starting over is not offered.
@export var in_battle: bool = false

var page: Page = Page.OPTIONS
var closing: bool = false
var tween: Tween = null
var preview_tween: Tween = null

@onready var el_shade: ColorRect = $Shade
@onready var el_board: Control = $Stage/Board
@onready var el_sign: TextureRect = $Stage/Sign
@onready var el_title: Label = $Stage/Sign/Title
@onready var el_options: Control = $Stage/Board/Options
@onready var el_music: PawSlider = $Stage/Board/Options/MusicSlider
@onready var el_sound: PawSlider = $Stage/Board/Options/SoundSlider
@onready var el_confirm: PawSwitch = $Stage/Board/Options/ConfirmSwitch
@onready var el_credits: ScrollContainer = $Stage/Board/Credits
@onready var el_credits_list: CreditsList = $Stage/Board/Credits/List
## Lets the credits fade out at the lower edge, which also tells that they go on.
@onready var el_fade: TextureRect = $Stage/Board/Fade
@onready var el_question: Label = $Stage/Board/Question
@onready var el_red_button: Button = $Stage/Board/Buttons/RedButton
@onready var el_credits_button: Button = $Stage/Board/Buttons/CreditsButton
@onready var el_main_button: Button = $Stage/Board/Buttons/MainButton
@onready var el_audio_sound: AudioStreamPlayer = $AudioSound
@onready var board_place: float = el_board.position.y
@onready var focus_frame: StyleBoxFlat = el_music.focus_frame as StyleBoxFlat


func _ready() -> void:
	for language: String in LANGUAGES:
		_get_language_button(language).pressed.connect(_on_language_pressed.bind(language))


## Shows what is set now and lets the clipboard drop in.
func open() -> void:
	closing = false
	el_music.set_value_no_signal(Config.music_volume)
	el_sound.set_value_no_signal(Config.sound_volume)
	el_confirm.put(Config.confirm)
	for language: String in LANGUAGES:
		_get_language_button(language).set_pressed_no_signal(language == Config.get_language())
	_show_page(Page.OPTIONS)
	modulate.a = 1.0
	el_shade.modulate.a = 0.0
	el_sign.scale = Vector2.ZERO
	el_board.position.y = board_place - 760.0
	show()
	_restart_tween()
	tween.tween_property(el_shade, "modulate:a", 1.0, 0.2)
	tween.tween_property(el_board, "position:y", board_place, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(el_sign, "scale", Vector2.ONE, 0.25).set_delay(0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Goes back a step: from the credits or the question to the options, and from there out.
func back() -> void:
	if closing:
		return
	if page != Page.OPTIONS:
		_show_page(Page.OPTIONS)
		return
	closing = true
	Config.save_settings()
	if preview_tween != null:
		preview_tween.kill()
		Global.set_game_volume(Global.SILENT)
	_restart_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.15)
	tween.chain().tween_callback(hide)
	closed.emit()


func _restart_tween() -> void:
	if tween != null:
		tween.kill()
	tween = create_tween().set_parallel().set_ignore_time_scale(true)


func _show_page(new_page: Page) -> void:
	var left: Page = page
	page = new_page
	el_title.text = TITLES[page]
	el_options.visible = page == Page.OPTIONS
	el_credits.visible = page == Page.CREDITS
	el_fade.visible = el_credits.visible
	el_question.visible = page == Page.START_OVER
	el_credits_button.visible = page == Page.OPTIONS
	el_red_button.visible = page == Page.START_OVER or (page == Page.OPTIONS and not in_battle)
	el_red_button.text = "options_erase" if page == Page.START_OVER else "options_start_over"
	el_red_button.disabled = Progress.get_total_stars() == 0
	el_red_button.modulate.a = 0.45 if el_red_button.disabled else 1.0
	match page:
		Page.OPTIONS:
			el_main_button.text = "options_done"
			if left == Page.CREDITS:
				el_credits_button.grab_focus()
			elif left == Page.START_OVER:
				el_main_button.grab_focus()
			else:
				el_music.grab_focus()
		Page.CREDITS:
			el_main_button.text = "options_back"
			el_credits_list.fill()
			el_credits.scroll_vertical = 0
			el_main_button.grab_focus()
		Page.START_OVER:
			el_main_button.text = "options_keep"
			el_question.text = tr("options_question").format([Progress.get_total_stars()])
			el_main_button.grab_focus()


## The frame around the chosen button only helps with keys, so a tap or a click hides it.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if (event is InputEventKey and (event as InputEventKey).keycode != KEY_BACK) or event is InputEventJoypadButton:
		focus_frame.border_color.a = 1.0
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		focus_frame.border_color.a = 0.0
	if page != Page.CREDITS:
		return
	for way: int in [-1, 1]:
		if event.is_action_pressed(&"ui_up" if way < 0 else &"ui_down", true):
			el_credits.scroll_vertical += way * SCROLL_STEP
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		back()
		get_viewport().set_input_as_handled()


func _get_language_button(language: String) -> Button:
	return el_options.get_node(LANGUAGES[language]) as Button


func _on_language_pressed(language: String) -> void:
	Config.set_language(language)


func _on_MusicSlider_value_changed(value: float) -> void:
	Config.set_music_volume(value)
	if not in_battle:
		return
	if preview_tween != null:
		preview_tween.kill()
	Global.set_game_volume(Global.game_volume)
	preview_tween = create_tween().set_ignore_time_scale(true)
	preview_tween.tween_method(Global.set_game_volume, Global.game_volume, Global.SILENT, 0.8).set_delay(PREVIEW_TIME)


func _on_MusicSlider_drag_ended(_changed: bool) -> void:
	Config.save_settings()


## With the keys every step is heard, with a finger only the place where the paw is let go.
func _on_SoundSlider_value_changed(value: float) -> void:
	Config.set_sound_volume(value)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		el_audio_sound.play()


func _on_SoundSlider_drag_ended(_changed: bool) -> void:
	Config.save_settings()
	el_audio_sound.play()


func _on_ConfirmSwitch_toggled(on: bool) -> void:
	Config.confirm = on
	Config.save_settings()


func _on_CreditsButton_pressed() -> void:
	_show_page(Page.CREDITS)


func _on_RedButton_pressed() -> void:
	if page == Page.OPTIONS:
		_show_page(Page.START_OVER)
		return
	Progress.reset()
	LevelMap.forget()
	_show_page(Page.OPTIONS)


func _on_MainButton_pressed() -> void:
	back()
