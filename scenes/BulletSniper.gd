extends Bullet

class_name BulletSniper

## High-velocity pinpoint sniper round fired by Sniper Cat (`Cat6`).
## Renders a tapered ballistic tracer streak and optionally applies a brief
## impact stun and path knockback when upgraded to Magnum Round.

## Duration in seconds that hit targets are stunned (0.0 until Magnum upgrade).
@export var stun_duration: float = 0.0
## Backward path push distance in pixels on impact (0.0 until Magnum upgrade).
@export var knockback_distance: float = 0.0
## Maximum visual length (pixels) of the trailing sniper tracer line.
@export var tracer_length: float = 175.0

var _origin: Vector2 = Vector2.ZERO
var _has_origin: bool = false

@onready var el_tracer: Line2D = get_node_or_null("TracerLine") as Line2D


## Records the muzzle world position where this sniper round was fired.
func set_origin(origin_pos: Vector2) -> void:
	_origin = origin_pos
	_has_origin = true


func _ready() -> void:
	super._ready()
	# Pinpoint sniper accuracy: no random scatter around target center.
	target_offset = Vector2.ZERO
	if !_has_origin:
		_origin = global_position
	_update_tracer()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if can_hit:
		_update_tracer()


## Updates the trailing tracer streak length from muzzle origin to current position.
func _update_tracer() -> void:
	if el_tracer == null:
		return
	var dist_from_origin: float = global_position.distance_to(_origin)
	var tail_len: float = minf(tracer_length, dist_from_origin)
	el_tracer.points = PackedVector2Array([Vector2(-tail_len, 0.0), Vector2(0.0, 0.0)])


## Applies Magnum impact stun/knockback (when unlocked) and resolves normal single-target impact.
func hit_target() -> void:
	if !can_hit:
		return
	if is_instance_valid(target) and target.alive and target.is_ready() and target.can_be_hit_by(self):
		if stun_duration > 0.0:
			target.apply_stun(stun_duration)
		if knockback_distance > 0.0 and !target.is_burrowed():
			target.t = maxf(0.0, target.t - knockback_distance)
			target.progress = target.t
			if is_instance_valid(target.el_tail_follow):
				target.el_tail_follow.progress = maxf(0.0, target.progress - 50.0)
	if el_tracer != null:
		el_tracer.visible = false
	await super.hit_target()
