@icon("res://assets/mouse04_body.png")
extends Mouse

class_name MouseMother

## Mother rat (Mamãe Rata) carrying her young on her back. Killing her lets them loose on the road,
## while a Fat Cat swallows the whole family. `Map` counts and spawns the young.

const RIDER_TEX: Texture2D = preload("res://assets/mouse01_body.png")
const RIDER_SCALE: float = 0.34
## Where each visible rider sits, relative to the center of the body sprite.
const RIDER_SPOTS: Array[Vector2] = [
	Vector2(-4.0, 0.0),
	Vector2(-17.0, -8.0),
	Vector2(-17.0, 8.0),
	Vector2(7.0, -9.0),
	Vector2(7.0, 9.0),
	Vector2(-29.0, 0.0),
]

## Speed compared with a regular mouse from the same wave.
@export var walk_speed_mult: float = 0.85

var _riders: Array[Sprite2D] = []
var _bob_time: float = 0.0


func _ready() -> void:
	speed *= walk_speed_mult
	super._ready()
	_sync_young_visual()


## Draws one small mouse on her back per young still carried, up to the number of spots.
func _sync_young_visual() -> void:
	for rider: Sprite2D in _riders:
		rider.queue_free()
	_riders.clear()
	var body: Sprite2D = $Sprite2D/SpriteBody
	for i: int in range(mini(young_count, RIDER_SPOTS.size())):
		var rider: Sprite2D = Sprite2D.new()
		rider.name = "Rider%d" % i
		rider.texture = RIDER_TEX
		rider.position = body.offset + RIDER_SPOTS[i]
		rider.scale = Vector2(RIDER_SCALE, RIDER_SCALE)
		# above armor scales, which use z_index 1
		rider.z_index = 2
		body.add_child(rider)
		_riders.append(rider)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_bob_time += delta
	for i: int in range(_riders.size()):
		_riders[i].rotation = sin(_bob_time * 7.0 + i * 1.9) * 0.22


func get_kind() -> String:
	return "mother"
