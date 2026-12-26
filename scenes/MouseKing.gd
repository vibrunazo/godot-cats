@icon("res://assets/mouse06_body.png")
extends Mouse

class_name MouseKing

## Rat King (Rei Rato), the boss: a huge, slow and heavily armored rat. Stuns, knockback and the stagger of
## a hit do not stop him, fur slows him half as much, and he is too big to swallow. Each time his health
## falls past one of `CALL_AT` he calls some of his `young_count` tiny guards. Guards he never called
## share his fate like the young of a mother: they scatter when he dies and steal cheese when he arrives.

## Shares of his health at which he calls guards.
const CALL_AT: Array[float] = [0.75, 0.5, 0.25]
## Called guards appear up to this many pixels behind him, and then run ahead.
const GUARD_TRAIL: float = 170.0
const HURT_COLOR: Color = Color(1.0, 0.45, 0.45)

## Pixels per second. The same every time, so that the fight does not depend on a lucky roll.
@export var walk_speed: float = 24.0
## Guards that answer each call.
@export var guards_per_call: int = 8
## Size at full health and right before he falls. Like other rats he shrinks as he is hurt.
@export var full_size: float = 2.3
@export var beaten_size: float = 1.6

var _calls: int = 0


func _ready() -> void:
	speed = walk_speed
	super._ready()
	$AudioCall.play()


func update_scale() -> void:
	var size: float = lerpf(beaten_size, full_size, health / max_health)
	scale = Vector2(size, size)


func can_be_swallowed() -> bool:
	return false


func apply_stun(_duration: float) -> void:
	pass


func push_back(_distance: float) -> void:
	pass


func apply_entangle(speed_mult: float = 0.70, duration: float = 3.5) -> void:
	super.apply_entangle((1.0 + speed_mult) / 2.0, duration)


func get_walk_anim_speed() -> float:
	return 0.7 * get_move_speed_mult()


## Keeps walking through the pain, and calls guards when he has lost enough health.
func _on_hurt() -> void:
	var flash: Tween = create_tween()
	flash.tween_property($Sprite2D, "modulate", Color.WHITE, 0.2).from(HURT_COLOR)
	while _calls < CALL_AT.size() and health <= max_health * CALL_AT[_calls]:
		_calls += 1
		call_guards()


## Lets the next guards loose behind him, with a fanfare.
func call_guards() -> void:
	map_ref.release_young(self, guards_per_call, GUARD_TRAIL)
	$AudioCall.pitch_scale = randf_range(1.05, 1.15)
	$AudioCall.play()
	var body: Sprite2D = $Sprite2D/SpriteBody
	var puff: Tween = create_tween()
	puff.tween_property(body, "scale", Vector2(1.18, 1.18), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	puff.tween_property(body, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func get_kind() -> String:
	return "king"
