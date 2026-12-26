extends Node

## Global autoload for shared debug flags, RNG, and audio bus volume helpers.
## Preserved from the original Godot 3 project; migrated to Godot 4 Tween API.

## Volume of a sound group that is not heard, in dB.
const SILENT: float = -80.0
## Milliseconds in which the back button counts only once, see `_notification()`.
const BACK_PAUSE: int = 200

var DEBUG: bool = false
var DEBUG_MAP_TIMER: bool = false
var DEBUG_MOUSE: bool = false
var DEBUG_WIN: bool = false
var DEBUG_WAVES: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var master_volume: float = -10.0
var game_volume: float = 0.0
## When the back button was last used, in milliseconds.
var last_back: int = -BACK_PAUSE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	print('global script is ready, DEBUG is %s' % DEBUG)
	set_volume(master_volume)
#	TranslationServer.set_locale('en')


## The back button of a phone does what Escape does: every screen that listens to `ui_cancel` goes back a step.
## `quit_on_go_back` is off in the project settings, otherwise it would close the game in the middle of a battle.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	# Android tells about the button twice, when it is pressed and when it is let go, but about a swipe only once.
	var now: int = Time.get_ticks_msec()
	if now - last_back < BACK_PAUSE:
		return
	last_back = now
	for down: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = &"ui_cancel"
		event.pressed = down
		Input.parse_input_event(event)


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.keycode == KEY_BACK and not key.pressed:
		last_back = Time.get_ticks_msec()


func set_volume(volume: float) -> void:
	set_bus_volume(volume)


func reset_volume() -> void:
	set_volume(master_volume)


func set_bus_volume(volume: float, bus: String = "Master") -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), volume)


func set_game_volume(volume: float) -> void:
#	print('fading game volume to %s' % volume)
	set_bus_volume(volume, "game")


func fade_out_game_volume() -> void:
#	print('fading out')
	var tween: Tween = get_tree().create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_method(Callable(self, "set_game_volume"), game_volume, SILENT, 0.8)


func fade_in_game_volume() -> void:
#	print('fading in')
	var tween: Tween = get_tree().create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_method(Callable(self, "set_game_volume"), SILENT, game_volume, 0.8)
