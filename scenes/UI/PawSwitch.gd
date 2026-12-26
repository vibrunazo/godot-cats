class_name PawSwitch
extends Button

## A switch drawn from the parts in assets/options: a groove that turns green and a paw that slides over.

const GROOVE_OFF: Texture2D = preload("res://assets/options/options_switch_off.png")
const GROOVE_ON: Texture2D = preload("res://assets/options/options_switch_on.png")
const KNOB: Texture2D = preload("res://assets/options/options_knob.png")
## Pixels of the pictures for a pixel of the screen.
const DETAIL: float = 2.0
const SLIDE_TIME: float = 0.16

## Frame that shows the focus.
@export var focus_frame: StyleBox

## Where the paw is, from 0 for off to 1 for on.
var slide: float = 0.0:
	set(value):
		slide = value
		queue_redraw()


func _ready() -> void:
	toggle_mode = true
	for part: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(part, StyleBoxEmpty.new())
	toggled.connect(_slide_to)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	if focus_frame != null:
		focus_frame.changed.connect(queue_redraw)


## Sets the switch without a sound, a signal or a movement.
func put(on: bool) -> void:
	set_pressed_no_signal(on)
	slide = 1.0 if on else 0.0


func _slide_to(on: bool) -> void:
	create_tween().set_ignore_time_scale(true).tween_property(self, "slide", 1.0 if on else 0.0, SLIDE_TIME).set_trans(Tween.TRANS_SINE)


func _draw() -> void:
	var area: Rect2 = Rect2(Vector2.ZERO, size)
	draw_texture_rect(GROOVE_OFF, area, false)
	draw_texture_rect(GROOVE_ON, area, false, Color(1.0, 1.0, 1.0, slide))
	if focus_frame != null and has_focus():
		draw_style_box(focus_frame, area.grow(-4.0))
	var knob: Vector2 = KNOB.get_size() / DETAIL
	var place: Vector2 = Vector2(lerpf(size.y / 2.0, size.x - size.y / 2.0, slide), size.y / 2.0)
	draw_texture_rect(KNOB, Rect2(place - knob / 2.0, knob), false)
