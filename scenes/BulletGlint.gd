extends Bullet

class_name BulletGlint

## Detective Cat projectile that hits burrowed rodents, flushes them out,
## and optionally reveals nearby burrowed targets in an area.

const REVEAL_PULSE_SCENE: PackedScene = preload("res://scenes/blast/Blast.tscn")

@export var hits_burrowed: bool = true
@export var reveals_burrowed: bool = true
@export var reveal_duration: float = 5.5
@export var reveal_permanent: bool = false
@export var reveal_aoe_radius: float = 0.0
@export var burrow_bonus_mult: float = 2.0
@export var exposed_bonus_mult: float = 1.0
@export var mark_mult: float = 1.0
@export var mark_duration: float = 0.0


## Flushes any nearby burrowed rodents in `reveal_aoe_radius`, then resolves normal hit impact.
func hit_target() -> void:
	if !can_hit:
		return
	if reveal_aoe_radius > 0.0:
		var pulse := REVEAL_PULSE_SCENE.instantiate() as Blast
		pulse.position = global_position
		pulse.modulate = Color(1.0, 0.9, 0.45, 0.42)
		get_parent().add_child(pulse)
		pulse.start(reveal_aoe_radius * 2.0)
		var mice: Array[Node] = get_tree().get_nodes_in_group("mice")
		for node: Node in mice:
			var m: Mouse = node as Mouse
			if m == null or !is_instance_valid(m) or m == target or !m.is_ready():
				continue
			if m.get_bullet_target().distance_to(global_position) <= reveal_aoe_radius:
				m.reveal(reveal_duration, reveal_permanent)
				if mark_mult > 1.0:
					m.apply_mark(mark_mult, mark_duration)
	await super.hit_target()
