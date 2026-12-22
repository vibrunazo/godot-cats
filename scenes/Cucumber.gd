extends Node2D

class_name Cucumber

## Cucumber tossed by a Prankster mouse. It lands beside a cat, scares it, lies there for a moment
## and fades away.

const FLIGHT_TIME: float = 0.45
const ARC_HEIGHT: float = 60.0
## Distance from the center of the cat to the landing spot.
const LANDING_GAP: float = 52.0
const LIE_TIME: float = 1.4


## Flies from `from` to a spot behind `cat`, then scares it for `fright` seconds. For `wary` seconds
## after that the cat cannot be scared again.
func fly(from: Vector2, cat: Cat, fright: float, wary: float) -> void:
	global_position = from
	# behind the cat, where it does not see it coming
	var behind: Vector2 = Vector2.LEFT.rotated(cat.get_node("Turret").global_rotation)
	var spot: Vector2 = cat.global_position + behind * LANDING_GAP
	var flight: Tween = create_tween()
	flight.tween_property(self, "global_position", spot, FLIGHT_TIME)
	flight.parallel().tween_property($Sprite2D, "rotation", TAU * 1.5 + randf_range(-0.6, 0.6), FLIGHT_TIME)
	flight.parallel().tween_method(_set_height, 0.0, 1.0, FLIGHT_TIME)
	flight.tween_callback(_land.bind(cat, fright, wary))
	flight.tween_interval(LIE_TIME)
	flight.tween_property(self, "modulate:a", 0.0, 0.4)
	flight.tween_callback(queue_free)


## Lifts the sprite along an arc; `along` runs from 0 at the throw to 1 at the landing.
func _set_height(along: float) -> void:
	var height: float = sin(along * PI)
	$Sprite2D.position.y = -height * ARC_HEIGHT
	$Sprite2D.scale = Vector2.ONE * lerpf(0.75, 1.05, height)


## Untyped `cat` because it may have been sold while the cucumber was in the air.
func _land(cat: Variant, fright: float, wary: float) -> void:
	$AudioLand.pitch_scale = randf_range(0.9, 1.15)
	$AudioLand.play()
	if is_instance_valid(cat):
		(cat as Cat).scare(fright, wary)
