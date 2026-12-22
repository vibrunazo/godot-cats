@icon("res://assets/cat09.png")
extends Cat

class_name Cat9

## Handy Cat (Gata Faz-Tudo): tosses mousetraps onto the road inside her circle, also while it is empty,
## and stops once enough of them are waiting. She never aims at a mouse herself. Burrowed mice pass
## under her traps, hopping kangaroo mice pass over them and tiny mice are too light to set them off.

const TRAP_SCENE: PackedScene = preload("res://scenes/Mousetrap.tscn")
## She starts turning toward the next spot this many seconds before she can toss again.
const TURN_AHEAD: float = 0.7
## She tosses once she faces the spot this closely, in radians.
const FACING: float = 0.25
## Traps lie at least this many pixels apart. A road with no room left makes her wait.
const TRAP_GAP: float = 20.0
## Time for a trap to reach the road and a little more, to toss ahead of a walking mouse.
const LEAD_TIME: float = 0.7

## Traps she keeps waiting at the same time.
@export var max_traps: int = 4
## Seconds each trap holds the mouse it catches.
@export var trap_stun: float = 0.8

## Reach of each snap in pixels, for mice beside the caught one. Zero until Cheese Bait is bought.
var snap_radius: float = 0.0
var _traps: Array[Mousetrap] = []
var _road_spots: PackedFloat32Array = PackedFloat32Array()
## Where the next trap goes, as a distance along the road. Negative while no spot is chosen.
var _next_spot: float = -1.0


func done_building(new_cell: Vector2i = Vector2i(0, 0)) -> void:
	super.done_building(new_cell)
	_road_spots = map_ref.get_road_spots(global_position, aggro_range)


## Shows how many traps she keeps waiting, next to the usual numbers.
func get_stats_text() -> String:
	return tr('cat_stats_traps') % [get_damage_text(), max_traps, aggro_range / 200.0, snappedf(get_cooldown(), 0.01)]


## She keeps track of the mice in range to toss ahead of them, but picks no target.
func search_new_target() -> void:
	_prune_aggro_list()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_scared() or (state != State.READY and state != State.ATTACK):
		return
	if _next_spot < 0.0:
		if _traps.size() >= max_traps or $Cooldown.time_left > TURN_AHEAD:
			return
		_next_spot = pick_spot()
		if _next_spot < 0.0:
			return
	var spot: Vector2 = map_ref.get_road_transform(_next_spot).origin
	turn_toward(spot)
	if is_ready() and absf(angle_difference($Turret.global_rotation, global_position.angle_to_point(spot))) < FACING:
		play_attack_anim()
		play_whoosh()
		$Cooldown.start(get_cooldown())


## Returns the spot in range that is furthest from every other trap, or -1 when the road is full.
## While mice are in range, only spots that one of them has yet to reach count.
func pick_spot() -> float:
	_prune_aggro_list()
	var reached: float = INF
	for m: Mouse in aggro_list:
		if can_target_mouse(m) and m.max_health > Mousetrap.TOO_LIGHT:
			reached = minf(reached, m.progress + Mousetrap.NOSE_AHEAD + m.speed * LEAD_TIME)
	if reached == INF or _road_spots.is_empty() or reached > _road_spots[_road_spots.size() - 1]:
		reached = 0.0
	var best: float = -1.0
	var best_gap: float = TRAP_GAP
	for at: float in _road_spots:
		if at < reached:
			continue
		var gap: float = map_ref.get_trap_gap(at)
		if gap > best_gap:
			best_gap = gap
			best = at
	return best


# called by the attack animation when the trap leaves the paw
func shoot() -> void:
	if _next_spot < 0.0:
		return
	var trap: Mousetrap = TRAP_SCENE.instantiate() as Mousetrap
	_traps.append(trap)
	trap.gone.connect(func() -> void: _traps.erase(trap))
	_tune(trap)
	map_ref.get_node("Traps").add_child(trap)
	trap.toss(map_ref, bullet_sprite.global_position, _next_spot)
	_next_spot = -1.0


## Gives a trap her current strength.
func _tune(trap: Mousetrap) -> void:
	trap.damage = get_damage()
	trap.stun = trap_stun
	trap.splash_radius = snap_radius


## Upgrades and cheers also reach the traps already lying on the road.
func _tune_all() -> void:
	for trap: Mousetrap in _traps:
		_tune(trap)


func on_cheer_changed() -> void:
	super.on_cheer_changed()
	_tune_all()


## Her traps leave with her.
func on_delete_confirm() -> void:
	for trap: Mousetrap in _traps.duplicate():
		trap.pick_up()
	super.on_delete_confirm()


## Assembly Line upgrade: sets traps `value` percent faster.
func up_assembly(value: float = 40.0) -> void:
	up_cooldown(value)


## Toolbox upgrade: keeps `value` more traps waiting.
func up_toolbox(value: int = 3) -> void:
	max_traps += value


## Stiff Spring upgrade: traps hit harder.
func up_spring(value: float = 35.0) -> void:
	up_damage(value)
	_tune_all()


## Cheese Bait upgrade: a snap also hits mice within `reach` centimeters of the trap.
func up_bait(reach: float = 30.0) -> void:
	snap_radius = reach * 2.0
	_tune_all()
