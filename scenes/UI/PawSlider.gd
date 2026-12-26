class_name PawSlider
extends HSlider

## A slider drawn from the parts in assets/options: a groove, a gold bar up to the value and a paw to drag.

const GROOVE: Texture2D = preload("res://assets/options/options_groove.png")
const FILL: Texture2D = preload("res://assets/options/options_fill.png")
const KNOB: Texture2D = preload("res://assets/options/options_knob.png")
## Pixels of the pictures for a pixel of the screen.
const DETAIL: float = 2.0
## How much larger the paw is while it is held.
const HELD_SCALE: float = 1.12

## Frame that shows the focus.
@export var focus_frame: StyleBox

var held: bool = false


func _ready() -> void:
	# The engine places the paw by the size of its own grabber, which stays invisible.
	var high: int = int(GROOVE.get_height() / DETAIL)
	var grabber: ImageTexture = ImageTexture.create_from_image(Image.create_empty(high, high, false, Image.FORMAT_RGBA8))
	for icon: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		add_theme_icon_override(icon, grabber)
	for part: StringName in [&"slider", &"grabber_area", &"grabber_area_highlight"]:
		add_theme_stylebox_override(part, StyleBoxEmpty.new())
	drag_started.connect(_hold.bind(true))
	drag_ended.connect(func(_changed: bool) -> void: _hold(false))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	if focus_frame != null:
		focus_frame.changed.connect(queue_redraw)


## Middle of the paw.
func get_knob_place() -> Vector2:
	var half: float = GROOVE.get_height() / DETAIL / 2.0
	return Vector2(lerpf(half, size.x - half, ratio), size.y / 2.0)


func _hold(now: bool) -> void:
	held = now
	queue_redraw()


func _draw() -> void:
	var high: float = GROOVE.get_height() / DETAIL
	var top: float = (size.y - high) / 2.0
	var place: Vector2 = get_knob_place()
	draw_texture_rect(GROOVE, Rect2(0.0, top, size.x, high), false)
	if ratio > 0.0:
		var share: float = place.x / size.x
		draw_texture_rect_region(FILL, Rect2(0.0, top, place.x, high), Rect2(0.0, 0.0, FILL.get_width() * share, FILL.get_height()))
	if focus_frame != null and has_focus():
		draw_style_box(focus_frame, Rect2(Vector2(0.0, top), Vector2(size.x, high)))
	var knob: Vector2 = KNOB.get_size() / DETAIL * (HELD_SCALE if held else 1.0)
	draw_texture_rect(KNOB, Rect2(place - knob / 2.0, knob), false)
