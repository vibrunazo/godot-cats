extends Control

class_name PauseMenu

## Name of the button that receives focus when the menu opens.
@export var focus_name: String = 'ResumeButton'

@onready var el_buttons: Control = $HBoxContainer
@onready var el_options: OptionsMenu = $OptionsMenu


## Grabs focus for the default button so keyboard/gamepad works.
func set_focus() -> void:
	var button: Button = get_node("HBoxContainer/%s" % focus_name)
	button.grab_focus()
	print('focused on %s, name is %s' % [button.name, focus_name])


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not get_tree().paused:
		return
	if event.is_action_pressed("ui_cancel"):
		pause(false)
		get_viewport().set_input_as_handled()


func toogle() -> void:
	pause(!get_tree().paused)


func pause(new_paused: bool = true) -> void:
	if new_paused:
		get_tree().paused = new_paused
		$AnimationPlayer.stop()
		$AnimationPlayer.play("start")
		audio_fade_out()
		$AudioStreamPlayer.play()
		set_focus()
	else:
#		Global.set_volume(-80)
		# A level that starts was not paused, and the way out would flash up.
		if visible:
			$AnimationPlayer.stop()
			$AnimationPlayer.play("stop")
		audio_fade_in()
		get_tree().paused = new_paused


func audio_fade_out() -> void:
	Global.fade_out_game_volume()


func audio_fade_in() -> void:
	Global.fade_in_game_volume()


func change_volume(val: float) -> void:
	Global.set_volume(val)


func _on_ResumeButton_pressed() -> void:
	pause(false)


func _on_RestartButton_pressed() -> void:
	pause(false)
	get_tree().reload_current_scene()


func _on_SettingsButton_pressed() -> void:
	el_buttons.hide()
	el_options.open()


func _on_OptionsMenu_closed() -> void:
	el_buttons.show()
	($HBoxContainer/SettingsButton as Button).grab_focus()


func _on_ExitButton_pressed() -> void:
	pause(false)
	MainScene.open_map(get_tree())
