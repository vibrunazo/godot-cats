@icon("res://assets/cat07.png")
extends Cat

class_name Cat7

## Ninja Cat (Gato Ninja): throws a volley of stars, one per mouse in range and furthest along first.
## Spare stars go round again, so a lone mouse takes the whole volley. Many small hits strip
## pangolin armor quickly, while plain high HP is better left to other cats.

## Seconds between stars. A full volley lands within one 0.2 s flinch, so it does not hold mice in place.
const STAR_GAP: float = 0.035
## Sideways pixels between neighboring stars as they leave the paw.
const STAR_SPREAD: float = 9.0

## Stars thrown per attack.
@export var star_count: int = 3


func _ready() -> void:
	super._ready()
	bullet_scene = preload("res://scenes/BulletStar.tscn")


## Shows the damage of each star and how many are thrown.
func get_damage_text() -> String:
	return "%s x%s" % [super.get_damage_text(), star_count]


## Returns the mice this volley is aimed at, furthest along the road first.
func pick_star_targets() -> Array[Mouse]:
	_prune_aggro_list()
	var found: Array[Mouse] = []
	for m: Mouse in aggro_list:
		if can_target_mouse(m):
			found.append(m)
	found.sort_custom(func(a: Mouse, b: Mouse) -> bool: return a.progress > b.progress)
	return found.slice(0, star_count)


## Throws the whole volley, a few hundredths of a second apart.
func shoot() -> void:
	var targets: Array[Mouse] = pick_star_targets()
	if targets.is_empty():
		return
	var volley: Tween = create_tween()
	for i: int in range(star_count):
		var side: float = (i - (star_count - 1) * 0.5) * STAR_SPREAD
		volley.tween_callback(_throw_star.bind(targets[i % targets.size()], side))
		volley.tween_interval(STAR_GAP)


## Throws one star at `mouse`, or at the next best mouse if that one is already gone.
func _throw_star(mouse: Variant, side: float) -> void:
	if can_target_mouse(mouse):
		fire_bullet_at(mouse as Mouse, side)
		return
	var others: Array[Mouse] = pick_star_targets()
	if !others.is_empty():
		fire_bullet_at(others[0], side)


## Extra Star and Star Storm upgrades: throws `value` more stars per attack.
func up_stars(value: int = 1) -> void:
	star_count += value


## Sharp Edge upgrade: every star hits harder.
func up_edge(value: float = 6.0) -> void:
	up_damage(value)


## Shadow Step upgrade: attacks more often.
func up_shadow(value: float = 30.0) -> void:
	up_cooldown(value)
