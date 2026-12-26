@icon("res://assets/mouse05_body.png")
extends Mouse

class_name MousePrankster

## Prankster mouse (Rato Brincalhão) in a jester's cap. Every few seconds he tosses a cucumber beside the
## nearest cat, who leaps in fright and stops attacking for a moment. The cucumber shows on his back
## shortly before a throw. A stun or a full bite stops him, slowing does not.

const CUCUMBER_SCENE: PackedScene = preload("res://scenes/Cucumber.tscn")
## Seconds before a throw at which the cucumber appears on his back.
const CARRY_TIME: float = 1.5

## Speed compared with a regular mouse from the same wave.
@export var walk_speed_mult: float = 1.1
## Seconds between throws.
@export var throw_period: float = 7.0
## How far he can throw, in pixels.
@export var throw_range: float = 220.0
## Seconds a cat stays frightened.
@export var fright_time: float = 2.5
## Seconds after a fright during which that cat cannot be scared again.
@export var wary_time: float = 8.0

var _throw_timer: float = 0.0
@onready var el_carried: Sprite2D = $Sprite2D/SpriteBody/Carried


func _ready() -> void:
	speed *= walk_speed_mult
	super._ready()
	# pranksters from one wave do not all throw at the same moment
	_throw_timer = rng.randf_range(0.5, 3.0)
	el_carried.visible = false


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if !is_ready() or is_stunned():
		return
	_throw_timer = maxf(0.0, _throw_timer - delta)
	el_carried.visible = _throw_timer <= CARRY_TIME
	if _throw_timer > 0.0:
		return
	var cat: Cat = pick_victim()
	if cat != null:
		throw_cucumber(cat)


## Returns the nearest cat within reach that is not still wary from an earlier fright. A cat that is
## eating or asleep counts too, although the cucumber is wasted on it.
func pick_victim() -> Cat:
	var best: Cat = null
	var best_distance: float = throw_range
	for cat: Cat in map_ref.get_cats():
		var distance: float = global_position.distance_to(cat.global_position)
		if distance <= best_distance and !cat.is_wary():
			best = cat
			best_distance = distance
	return best


func throw_cucumber(cat: Cat) -> void:
	_throw_timer = throw_period
	el_carried.visible = false
	$AudioGiggle.pitch_scale = randf_range(0.92, 1.12)
	Sfx.play_in_crowd($AudioGiggle, &"giggle")
	var cucumber: Cucumber = CUCUMBER_SCENE.instantiate() as Cucumber
	map_ref.get_node("Actors").add_child(cucumber)
	cucumber.fly(el_carried.global_position, cat, fright_time, wary_time)


func get_kind() -> String:
	return "prankster"
