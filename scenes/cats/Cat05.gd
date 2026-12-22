@icon("res://assets/cat05.png")
extends Cat

class_name Cat5

## Furry Cat (Gata Peluda): short-range fluffy tuxedo cat that throws furballs
## to entangle mice's legs, slowing regular mice to 70% speed and grounding
## kangaroo mice so they lose their hop and walk at entangled regular speed.

## Movement speed multiplier applied to entangled mice (0.70 = 70% walk speed).
@export var entangle_speed_mult: float = 0.70
## Duration in seconds that thrown fur entangles a mouse's legs.
@export var entangle_duration: float = 4.0
## Optional splash radius (pixels) unlocked by Shedding upgrades.
@export var entangle_aoe_radius: float = 0.0


func _ready() -> void:
	super._ready()
	bullet_scene = preload("res://scenes/BulletFur.tscn")


## Prioritizes unentangled mice furthest along the path so slows spread across packs
## (especially stopping hopping kangaroo mice); falls back to refreshing the soonest-expiring slow.
func search_new_target() -> void:
	_prune_aggro_list()
	if aggro_list.size() == 0:
		return
	var best_unentangled: Mouse = null
	var best_unentangled_score: float = -1.0
	var best_refresh: Mouse = null
	var lowest_timer: float = INF
	for m: Mouse in aggro_list:
		if !can_target_mouse(m):
			continue
		if !m.is_entangled():
			# Slight preference for grounding hopping kangaroo mice alongside path progress.
			var score: float = m.progress + (180.0 if m is MouseKangaroo else 0.0)
			if score > best_unentangled_score:
				best_unentangled_score = score
				best_unentangled = m
		elif m.entangle_timer < lowest_timer:
			lowest_timer = m.entangle_timer
			best_refresh = m
	var best: Mouse = best_unentangled if best_unentangled != null else best_refresh
	if best != null:
		acquire_new_target(best)


## Re-evaluates target when cooldown finishes so already-entangled mice yield to fresh ones.
func _on_Cooldown_timeout() -> void:
	super._on_Cooldown_timeout()
	if is_ready() and is_instance_valid(target) and target.is_entangled():
		search_new_target()


## Configures entangle speed multiplier, duration, and optional AoE splash on each thrown BulletFur.
func _configure_bullet(bullet: Bullet) -> void:
	var fur: BulletFur = bullet as BulletFur
	if fur == null:
		return
	fur.entangle_speed_mult = entangle_speed_mult
	fur.entangle_duration = entangle_duration
	fur.entangle_aoe_radius = entangle_aoe_radius


## Shedding Season upgrade: furballs burst to entangle nearby mice and last longer.
func up_shed(value: float = 20.0) -> void:
	up_range(value)
	entangle_aoe_radius = 95.0
	entangle_duration = 5.0


## Mega Hairball upgrade: wider splash, thicker slow (55% speed), longer duration, and extra damage.
func up_hairball(value: float = 8.0) -> void:
	up_damage(value)
	entangle_aoe_radius = 135.0
	entangle_speed_mult = 0.55
	entangle_duration = 6.0


## Extra Fluff upgrade: extends short-range throw reach and speeds up attack cooldown.
func up_fluff(value: float = 30.0) -> void:
	up_range(value)
	up_cooldown(20.0)


## Furious Grooming upgrade: rapid furball throws and increased damage.
func up_groom(value: float = 10.0) -> void:
	up_damage(value)
	up_cooldown(25.0)
