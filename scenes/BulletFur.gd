extends Bullet

class_name BulletFur

## Short-range furball thrown by Furry Cat (`Cat5`). Entangles enemy mice's legs
## on impact, slowing regular mice to 70% move speed and grounding kangaroo mice
## into regular walking animation at entangled regular mouse speed.

const FUR_PULSE_SCENE: PackedScene = preload("res://scenes/blast/Blast.tscn")

## Move-speed multiplier applied to entangled mice (0.70 = 70% walk speed).
@export var entangle_speed_mult: float = 0.70
## Duration in seconds that fur remains tangled around the target's legs.
@export var entangle_duration: float = 4.0
## Optional splash radius (pixels) to entangle nearby exposed mice on impact.
@export var entangle_aoe_radius: float = 0.0


## Entangles nearby exposed mice when upgraded with AoE splash, then resolves normal impact.
func hit_target() -> void:
	if !can_hit:
		return
	if entangle_aoe_radius > 0.0:
		var pulse := FUR_PULSE_SCENE.instantiate() as Blast
		pulse.position = global_position
		pulse.modulate = Color(0.92, 0.94, 0.98, 0.38)
		get_parent().add_child(pulse)
		pulse.start(entangle_aoe_radius * 2.0)
		var mice: Array[Node] = get_tree().get_nodes_in_group("mice")
		for node: Node in mice:
			var m: Mouse = node as Mouse
			if m == null or !is_instance_valid(m) or m == target or !m.is_ready() or m.is_burrowed():
				continue
			if m.get_bullet_target().distance_to(global_position) <= entangle_aoe_radius:
				m.apply_entangle(entangle_speed_mult, entangle_duration)
	await super.hit_target()
