extends Control

class_name LevelMap

## The map of all jobs: a painting with a stop for every level. The agency's van drives to the next job once the job before
## is done. A tap on an open stop sends the van there, a second one skips the drive. Where the van waits, the stop lights up
## and shows a button, which starts the level. The painting comes from
## `tools/map_art/map_final.jpg`, the places of the stops and the road from `tools/map_art/paint/guide_stand.json`.

## The player wants to go back to the title. Scenes that use this map connect to this signal, since the export drops
## connections made straight to a button inside an instanced scene.
signal back_pressed

## Size of the painting in the pixels of the game. A screen shows the middle of it.
const MAP_SIZE: Vector2 = Vector2(1935.0, 1290.0)
## The van waits this far before a stop, in pixels along the road.
const VAN_GAP: float = 96.0
## Speed of the van in pixels per second, and the longest drive in seconds.
const VAN_SPEED: float = 260.0
const LONGEST_DRIVE: float = 3.0
## The same for a drive to a stop the player tapped, who does not want to wait.
const HURRY_SPEED: float = 480.0
const SHORTEST_HURRY: float = 0.5
const LONGEST_HURRY: float = 1.3
## How long the van takes to turn around, in seconds.
const TURNING: float = 0.25
## The tip of the start button, in its own pixels, and how far above the middle of the medallion it points.
const START_TIP: Vector2 = Vector2(110.0, 110.0)
const START_HEIGHT: float = 50.0
## How far the map has faded in before it takes taps, so the second half of a double tap on Play starts no level.
const SHOWN_ENOUGH: float = 0.6

## The van starts to brake this many seconds before it stands still.
const BRAKING: float = 0.4
## Where the post of the diner's sign stands. The van passes behind the sign once it is farther up than this.
const SIGN_POST_Y: float = 822.0

## Which way the road runs on the ground at each of its points, in degrees: 0 right, 90 away, 180 left. The picture alone
## cannot tell, since a road that climbs a bridge looks like one that turns away.
@export var road_headings: PackedFloat32Array

## Level where the van is, so it is still there after a battle.
static var van_level: String = ""
## The furthest job the player has seen the van open. The van drives to the next one after the battle that won it.
static var newest_level: String = ""

## New job the van is on its way to. Its padlock comes off when the van arrives.
var arriving: String = ""
## Level the van is on its way to because the player tapped it.
var chosen: String = ""
## Level where the van waits, which the start button starts. Empty while the van drives.
var ready_level: String = ""
var van_tween: Tween = null
var start_tween: Tween = null
## Where the van is along the road, and how far it is turned away from the way the road runs, in degrees: 0 when it
## drives to later levels, half a turn either way when it drives back.
var van_place: float = 0.0
var van_turn: float = 0.0
## How far along the road each of its points is.
var road_places: PackedFloat32Array = []

@onready var el_stage: Control = $Stage
@onready var el_road: Path2D = $Stage/Road
@onready var el_stops: Control = $Stage/Stops
@onready var el_van: MapVan = $Stage/Van
## Layer above the van for what it drives behind: the cats beside the road and the sign of the diner, which
## `tools/map_art/cut_front.py` cut out of the ground picture.
@onready var el_front: Control = $Stage/Front
@onready var el_diner_sign: Sprite2D = $Stage/Front/DinerSign
@onready var el_birds: MapBirds = $Stage/Birds
@onready var el_start: Button = $Stage/StartButton
@onready var el_total: Label = $Total/Label
@onready var el_unlock: Button = $UnlockButton
@onready var el_drive_audio: AudioStreamPlayer = $AudioDrive
@onready var el_honk_audio: AudioStreamPlayer = $AudioHonk
@onready var el_open_audio: AudioStreamPlayer = $AudioOpen
@onready var el_locked_audio: AudioStreamPlayer = $AudioLocked
@onready var drive_volume: float = el_drive_audio.volume_db


func _ready() -> void:
	for i: int in range(el_road.curve.point_count):
		road_places.append(el_road.curve.get_closest_offset(el_road.curve.get_point_position(i)))
	for stop: MapStop in el_stops.get_children():
		stop.el_cats.reparent(el_front)
	for level: String in GameData.LEVELS:
		get_stop(level).pressed.connect(_on_stop_pressed.bind(level))
	el_unlock.visible = OS.is_debug_build()
	resized.connect(_fit)
	_fit()
	refresh()


## Returns the stop of a level.
func get_stop(level: String) -> MapStop:
	return el_stops.get_node(level) as MapStop


## Puts the middle of the painting in the middle of the screen, and enlarges it only for screens it cannot cover.
func _fit() -> void:
	var cover: float = maxf(1.0, maxf(size.x / MAP_SIZE.x, size.y / MAP_SIZE.y))
	el_stage.scale = Vector2.ONE * cover
	el_stage.position = (size - MAP_SIZE * cover) / 2.0


## Updates every level's stars and locks.
func refresh() -> void:
	for level: String in GameData.LEVELS:
		get_stop(level).refresh(level == arriving)
	el_total.text = "%d/%d" % [Progress.get_total_stars(), GameData.LEVELS.size() * Progress.MAX_STARS]
	el_unlock.text = "levelmenu_lock" if Config.unlock_all else "levelmenu_unlock"


## Shows the map with the next job chosen. If the last battle won a new job, the van drives there. Otherwise it stays
## where the player sent it.
func open() -> void:
	var goal: String = Progress.get_current_level()
	var news: int = GameData.LEVELS.find(goal) - GameData.LEVELS.find(newest_level)
	var start: String = van_level
	var drives: bool = not newest_level.is_empty() and news > 0 and start != goal
	if newest_level.is_empty() or news != 0:
		van_level = goal
	newest_level = goal
	arriving = goal if drives and not Config.unlock_all else ""
	refresh()
	get_stop(goal).grab_focus()
	if drives:
		_drive(start, goal)
	else:
		_park(van_level)


## Starts a level, if it is open.
func play_level(level: String) -> void:
	if Progress.is_unlocked(level):
		get_tree().change_scene_to_file("res://scenes/maps/%s.tscn" % level)


## Sends the van to an open level. Doing it again skips the drive.
func travel(level: String) -> void:
	if ready_level == level:
		# The van is here already, so all that is left is the button.
		_pop_start(0.85)
		el_start.grab_focus()
		return
	if arriving == level:
		_stop_van()
		_put_van(_get_van_place(level))
		_arrive()
		return
	if chosen == level:
		_stop_van()
		_put_van(_get_van_place(level))
		_wait_at(level)
		return
	if not arriving.is_empty():
		arriving = ""
		refresh()
	_stop_van()
	_hide_start()
	chosen = level
	van_tween = create_tween()
	var way: float = _get_van_place(level) - van_place
	if (way > 0.0) != (absf(van_turn) < 90.0):
		van_tween.tween_method(_turn_van, van_turn, _get_turn_back() if way < 0.0 else 0.0, TURNING)
	var time: float = clampf(absf(way) / HURRY_SPEED, SHORTEST_HURRY, LONGEST_HURRY)
	el_drive_audio.play()
	el_van.depart()
	van_tween.tween_method(_put_van, van_place, van_place + way, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_brake_at(time)
	van_tween.tween_callback(_wait_at.bind(level))


## Lets the van brake and its engine die down at the end of a drive that takes `time` seconds.
func _brake_at(time: float) -> void:
	var start: float = maxf(time - BRAKING, 0.0)
	van_tween.parallel().tween_callback(el_van.brake).set_delay(start)
	van_tween.parallel().tween_property(el_drive_audio, "volume_linear", 0.0, BRAKING).set_delay(start)


## The van has come to the level the player tapped: it honks, faces the stop and the level can start.
func _wait_at(level: String) -> void:
	_stop_van()
	van_level = level
	el_van.arrive()
	el_honk_audio.play()
	if not is_zero_approx(van_turn):
		van_tween = create_tween()
		van_tween.tween_method(_turn_van, van_turn, 0.0, TURNING)
	_show_start(level)


## Lights up the stop where the van waits and shows the button that starts its level.
func _show_start(level: String) -> void:
	_hide_start()
	ready_level = level
	var stop: MapStop = get_stop(level)
	stop.light_up(true)
	el_start.position = stop.get_point() - START_TIP - Vector2(0.0, START_HEIGHT)
	# The arrow keys lead on to where they would from the stop.
	for side: String in ["left", "top", "right", "bottom"]:
		var neighbor: NodePath = stop.get("focus_neighbor_" + side)
		el_start.set("focus_neighbor_" + side, el_start.get_path_to(stop.get_node(neighbor)) if not neighbor.is_empty() else NodePath("."))
	el_start.show()
	_pop_start(0.0)
	if stop.has_focus():
		el_start.grab_focus()


func _hide_start() -> void:
	if ready_level.is_empty():
		return
	get_stop(ready_level).light_up(false)
	if el_start.has_focus():
		get_stop(ready_level).grab_focus()
	ready_level = ""
	el_start.hide()


## Lets the start button spring up from its tip, which points at the stop, and then breathe until it is pressed.
func _pop_start(from: float) -> void:
	if start_tween != null:
		start_tween.kill()
	el_start.scale = Vector2.ONE * from
	start_tween = create_tween()
	start_tween.tween_property(el_start, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	start_tween.tween_callback(_breathe)


func _breathe() -> void:
	start_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	start_tween.tween_property(el_start, "scale", Vector2.ONE * 1.05, 0.6)
	start_tween.tween_property(el_start, "scale", Vector2.ONE, 0.6)


## Where the van waits for a level, as a distance along the road.
func _get_van_place(level: String) -> float:
	return el_road.curve.get_closest_offset(get_stop(level).get_point()) - VAN_GAP


func _stop_van() -> void:
	chosen = ""
	if van_tween != null:
		van_tween.kill()
	_stop_engine()


func _stop_engine() -> void:
	el_drive_audio.stop()
	el_drive_audio.volume_db = drive_volume


func _park(level: String) -> void:
	_stop_van()
	van_turn = 0.0
	_put_van(_get_van_place(level))
	el_van.park()
	_show_start(level)


func _drive(start: String, goal: String) -> void:
	_stop_van()
	_hide_start()
	var from: float = _get_van_place(start)
	var to: float = _get_van_place(goal)
	var time: float = clampf(absf(to - from) / VAN_SPEED, 0.5, LONGEST_DRIVE)
	van_place = from
	van_turn = 0.0 if to > from else _get_turn_back()
	_put_van(from)
	van_tween = create_tween()
	# The map is still fading in at first.
	van_tween.tween_interval(0.5)
	van_tween.tween_callback(el_drive_audio.play)
	van_tween.tween_callback(el_van.depart)
	van_tween.tween_method(_put_van, from, to, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_brake_at(time)
	van_tween.tween_callback(_arrive)


func _arrive() -> void:
	el_van.arrive()
	_stop_engine()
	el_honk_audio.play()
	van_tween = create_tween()
	van_tween.tween_interval(0.3)
	van_tween.tween_callback(_open_arrived)
	# The padlock comes off first.
	van_tween.tween_interval(0.0 if arriving.is_empty() else 0.45)
	van_tween.tween_callback(_show_start.bind(van_level))


## Opens the job the van came for, unless the switch for test builds has done that already.
func _open_arrived() -> void:
	if arriving.is_empty():
		return
	var stop: MapStop = get_stop(arriving)
	arriving = ""
	el_open_audio.play()
	stop.open_up()


## Half a turn in the direction that shows the front of the van on the way.
func _get_turn_back() -> float:
	return -180.0 if _get_heading(van_place) < 90.0 else 180.0


## Turns the van on the spot. 0 faces later levels, half a turn earlier ones.
func _turn_van(turn: float) -> void:
	van_turn = turn
	_put_van(van_place)


## Puts the van on the road, facing the way it goes there.
func _put_van(distance: float) -> void:
	var curve: Curve2D = el_road.curve
	var ahead: Vector2 = curve.sample_baked(distance + 12.0) - curve.sample_baked(maxf(distance - 12.0, 0.0))
	var heading: float = _get_heading(distance)
	# A flat road that way would run in this direction on the screen. What is left is the slope of a bridge.
	var flat: Vector2 = Vector2(cos(deg_to_rad(heading)), -sin(deg_to_rad(heading)) * sin(MapVan.ELEVATION))
	el_van.position = curve.sample_baked(distance)
	el_van.driven += absf(distance - van_place)
	el_van.face(heading + van_turn, flat.angle_to(ahead))
	van_place = distance
	el_diner_sign.visible = el_van.position.y < SIGN_POST_Y


## Which way the road runs on the ground at a distance along it.
func _get_heading(distance: float) -> float:
	var next: int = clampi(road_places.bsearch(distance), 1, road_places.size() - 1)
	var share: float = inverse_lerp(road_places[next - 1], road_places[next], distance)
	return lerpf(road_headings[next - 1], road_headings[next], clampf(share, 0.0, 1.0))


func _on_stop_pressed(level: String) -> void:
	if modulate.a < SHOWN_ENOUGH:
		return
	if Progress.is_unlocked(level):
		travel(level)
	else:
		el_locked_audio.play()
		get_stop(level).rattle()


func _on_StartButton_pressed() -> void:
	if modulate.a >= SHOWN_ENOUGH:
		play_level(ready_level)


## Forgets where the van was, for a game that starts over.
static func forget() -> void:
	van_level = ""
	newest_level = ""


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_BackButton_pressed()


func _on_BackButton_pressed() -> void:
	_stop_van()
	back_pressed.emit()


func _on_UnlockButton_pressed() -> void:
	Config.set_unlock_all(not Config.unlock_all)
	arriving = ""
	refresh()
	get_stop(Progress.get_current_level()).grab_focus()
	if ready_level == Progress.get_current_level():
		el_start.grab_focus()
	if not Progress.is_unlocked(van_level if chosen.is_empty() else chosen):
		van_level = Progress.get_current_level()
		_park(van_level)
