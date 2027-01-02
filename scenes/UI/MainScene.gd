extends Node2D

class_name MainScene

## The title and the level map behind it.

const SCENE: String = "res://scenes/maps/MainScene.tscn"

## The next time this scene opens, it shows the map instead of the title.
static var starts_on_map: bool = false

## How long a song takes to fade out when the other screen's song starts, in seconds.
@export var music_fade: float = 1.2
## How long the title takes to appear out of the dark when the game starts, in seconds. Lightning and music wait for it.
@export var fade_in: float = 2.0

@onready var el_mainmenu: MainMenu = $"%MainMenu"
@onready var el_options: OptionsMenu = $CanvasLayer/OptionsMenu
@onready var el_map: LevelMap = $CanvasLayer/LevelMap
@onready var el_painting: TitlePainting = $CanvasLayer/Painting
@onready var el_curtain: ColorRect = $CanvasLayer/Curtain
@onready var el_title_music: AudioStreamPlayer = $AudioTitle
@onready var el_map_music: AudioStreamPlayer = $AudioMap
enum State {START, MAP}
var state: int = State.START
var music_tween: Tween
var curtain_tween: Tween
## The first lightning has struck, which brings in the name of the game and its song.
var opened: bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Global.reset_volume()
#	el_mainmenu.set_focus()
	if starts_on_map:
		starts_on_map = false
		el_curtain.hide()
		_show_map()
		# Only the end of the fade is left, so the map is there at once.
		$Anim.advance($Anim.current_animation_length)
	else:
		reset_focus()
		_fade_in()


## Shows the title out of the dark. The fight starts only when it is there in full, so nobody misses the first hit.
func _fade_in() -> void:
	el_curtain.show()
	# The first frames after loading can take long, which would swallow a part of the fade.
	for i: int in range(2):
		await get_tree().process_frame
	# Someone in a hurry may have pressed a button in the meantime.
	if not opened:
		_lift_curtain(fade_in)
		curtain_tween.tween_callback(_open_title)


func _lift_curtain(seconds: float) -> void:
	if curtain_tween:
		curtain_tween.kill()
	curtain_tween = create_tween()
	curtain_tween.tween_property(el_curtain, "color:a", 0.0, seconds)
	curtain_tween.tween_callback(el_curtain.hide)


func _open_title() -> void:
	if not opened:
		opened = true
		el_painting.open()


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
	# The title may still be fading in. What its first lightning shows has to be there when the player comes back.
	if el_curtain.visible:
		_lift_curtain($Anim.current_animation_length)
	_open_title()
	el_painting.calm = true
	_change_music(el_title_music, el_map_music)
	el_map.show()
	el_map.open()

func _on_LevelMap_back_pressed() -> void:
	$Anim.play_backwards("out")
	state = State.START
	el_painting.calm = false
	_change_music(el_map_music, el_title_music)
	_show_title(true)
	el_mainmenu.set_focus()

## The lightning brings in the title, and the first one also the song, which opens with a hit.
func _on_Painting_struck(power: float) -> void:
	el_mainmenu.strike_title(power)
	if state == State.START and not el_title_music.playing:
		el_title_music.play()

## Starts the song of the screen that opens, while the one of the screen that closes fades out. A song that is still
## fading out when its screen opens again comes back instead of starting over.
func _change_music(from: AudioStreamPlayer, to: AudioStreamPlayer) -> void:
	if music_tween:
		music_tween.kill()
	if not to.playing:
		to.volume_linear = 1.0
		to.play()
	if from.playing:
		music_tween = create_tween().set_parallel()
		music_tween.tween_property(to, "volume_linear", 1.0, music_fade)
		music_tween.tween_property(from, "volume_linear", 0.0, music_fade)
		music_tween.tween_callback(from.stop).set_delay(music_fade)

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
