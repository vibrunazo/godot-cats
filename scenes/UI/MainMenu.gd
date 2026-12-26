extends Control

class_name MainMenu

## The Play button was pressed. Scenes that use this menu connect to this signal, since the export
## drops connections made straight to a button inside an instanced scene.
signal play_pressed
## The Settings button was pressed.
signal settings_pressed

## Name of the button that receives focus when the menu opens.
@export var focus_name: String = "PlayButton"


var title_color: Color
var title_shown: bool = false

@onready var el_title: Label = $Title


func _ready() -> void:
	title_color = el_title.get_theme_color("font_color")
	el_title.modulate.a = 0.0


## Slams the title in with the first lightning, like the names before a fight. Later ones light it up.
func strike_title(power: float) -> void:
	var tween: Tween = create_tween().set_parallel()
	if not title_shown:
		title_shown = true
		el_title.scale = Vector2.ONE * 2.4
		tween.tween_property(el_title, "modulate:a", 1.0, 0.12)
		tween.tween_property(el_title, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		tween.tween_property(el_title, "scale", Vector2.ONE, 0.5).from(Vector2.ONE * (1.0 + 0.05 * power)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(el_title, "theme_override_colors/font_color", title_color, 0.7).from(title_color.lerp(Color.WHITE, power))


## Grabs focus for the default button so keyboard/gamepad works.
func set_focus() -> void:
	var button: Button = get_node("Buttons/%s" % focus_name)
	button.grab_focus()


func _on_PlayButton_pressed() -> void:
	play_pressed.emit()


func _on_SettingsButton_pressed() -> void:
	settings_pressed.emit()


func _on_ExitButton_pressed() -> void:
	get_tree().quit()
