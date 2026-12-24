extends Control

class_name MainMenu

## Name of the button that receives focus when the menu opens.
@export var focus_name: String = "PlayButton"


## Grabs focus for the default button so keyboard/gamepad works.
func set_focus() -> void:
	var button: Button = get_node("Buttons/%s" % focus_name)
	button.grab_focus()


func _on_ExitButton_pressed() -> void:
	get_tree().quit()
