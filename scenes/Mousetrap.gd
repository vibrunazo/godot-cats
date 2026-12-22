extends Node2D

class_name Mousetrap

## Mousetrap set by a Handy Cat. It waits on the road, at a distance along it, until a mouse steps on it.
## `Map` finds which mice walk over which traps, so no physics is involved. Being hit by a trap is an
## ordinary hit: it breaks one armor scale or takes health, and the mouse is held in place for a moment.

## Emitted when the trap leaves the road, snapped or picked up.
signal gone

enum State {FLYING, WAITING, SPENT}

const SNAPPED_TEX: Texture2D = preload("res://assets/mousetrap_snapped.png")
const RING_TEX: Texture2D = preload("res://assets/shockwave.png")
const RING_COLOR: Color = Color(1.0, 0.86, 0.35, 0.9)
const FLIGHT_TIME: float = 0.45
const ARC_HEIGHT: float = 70.0
## The nose of a mouse is about this many pixels ahead of its center, and it is what reaches the bait.
const NOSE_AHEAD: float = 24.0
## Mice born with this much health or less are too light to set a trap off.
const TOO_LIGHT: float = 8.0
## Drawing order in the air, above mice and cats. On the ground traps lie below the mice.
const FLYING_Z: int = 30

## Read by `Mouse.on_hit`, like the damage of a bullet.
var damage: float = 50.0
## Seconds the caught mouse is held for.
var stun: float = 0.8
## Mice this close to the snap are hit as well. Zero until the Handy Cat has Cheese Bait.
var splash_radius: float = 0.0
## Pixels from the start of the road.
var distance: float = 0.0
var state: int = State.FLYING
var map_ref: Map = null


## Flies from `from` to the spot `at` pixels along the road, where it starts waiting for mice.
func toss(map: Map, from: Vector2, at: float) -> void:
	map_ref = map
	distance = at
	z_index = FLYING_Z
	var spot: Transform2D = map.get_road_transform(at)
	global_position = from
	rotation = spot.get_rotation()
	map.add_trap(self)
	var flight: Tween = create_tween()
	flight.tween_property(self, "global_position", spot.origin, FLIGHT_TIME)
	flight.parallel().tween_property($Sprite2D, "rotation", TAU, FLIGHT_TIME)
	flight.parallel().tween_method(_set_height, 0.0, 1.0, FLIGHT_TIME)
	flight.tween_callback(_land)


## Lifts the sprite along an arc; `along` runs from 0 at the throw to 1 at the landing.
func _set_height(along: float) -> void:
	var height: float = sin(along * PI)
	$Sprite2D.position = Vector2(0.0, -height * ARC_HEIGHT).rotated(-rotation)
	$Sprite2D.scale = Vector2.ONE * lerpf(1.0, 1.35, height)


func _land() -> void:
	z_index = 0
	$Sprite2D.rotation = 0.0
	state = State.WAITING
	$AudioLand.pitch_scale = randf_range(0.9, 1.15)
	$AudioLand.play()


## Returns true when `mouse` would set this trap off by stepping on it now.
func can_catch(mouse: Mouse) -> bool:
	return state == State.WAITING and mouse.max_health > TOO_LIGHT and mouse.is_on_ground()


## Snaps on `mouse`, and with Cheese Bait hits the mice right beside it too.
func snap(mouse: Mouse) -> void:
	_leave_road()
	var beside: Array[Mouse] = []
	if splash_radius > 0.0:
		beside = map_ref.get_mice_near(global_position, splash_radius)
		_show_ring()
	mouse.apply_stun(stun)
	mouse.on_hit(self)
	for other: Mouse in beside:
		if other != mouse and other.is_on_ground():
			other.on_hit(self)
	map_ref.shake_for_hit(damage, splash_radius > 0.0)
	$AudioSnap.pitch_scale = randf_range(0.92, 1.12)
	$AudioSnap.play()
	$Sprite2D.texture = SNAPPED_TEX
	var jolt: Tween = create_tween()
	jolt.tween_property($Sprite2D, "scale", Vector2(1.45, 1.45), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	jolt.tween_property($Sprite2D, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	jolt.tween_interval(stun)
	_fade(jolt)


## Takes the trap off the road without snapping, when the cat who set it leaves.
func pick_up() -> void:
	if state == State.SPENT:
		return
	_leave_road()
	_fade(create_tween())


func _leave_road() -> void:
	state = State.SPENT
	map_ref.remove_trap(self)
	gone.emit()


func _fade(tween: Tween) -> void:
	tween.tween_property(self, "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)


func _show_ring() -> void:
	var ring: Sprite2D = Sprite2D.new()
	ring.texture = RING_TEX
	ring.modulate = RING_COLOR
	ring.scale = Vector2(0.1, 0.1)
	add_child(ring)
	var full: float = splash_radius * 2.0 / RING_TEX.get_width()
	var wave: Tween = ring.create_tween()
	wave.tween_property(ring, "scale", Vector2(full, full), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	wave.parallel().tween_property(ring, "modulate:a", 0.0, 0.32).set_ease(Tween.EASE_IN)
	wave.tween_callback(ring.queue_free)
