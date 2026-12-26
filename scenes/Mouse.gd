@icon("res://assets/mouse01.png")
extends PathFollow2D

class_name Mouse
signal killed
signal cheese
signal burrowed_changed(is_burrowed: bool)

const FUR_TANGLE_TEX: Texture2D = preload("res://assets/fur_tangle.png")
const MOUSE_ARMOR_SCENE: PackedScene = preload("res://scenes/MouseArmor.tscn")

## Health of each young mouse released by a mother.
const YOUNG_HEALTH: float = 8.0
## A mouse with at least this much health counts as a big one.
const BIG_HEALTH: float = 150.0

var t: float = 0.0
@export var speed := 50.0
@export var max_health := 50.0
@export var OFFSET_RANGE := 15
## Starting number of pangolin armor scales applied to this rat when spawned.
@export var starting_armor: int = 0
## Offset from `SpriteBody.offset` to the center of this rat's armored back zone.
@export var armor_offset: Vector2 = Vector2(-12.0, 0.0)
## Back dimensions (length x width) used by `MouseArmor` to tile ordered pangolin scale rows.
@export var armor_size: Vector2 = Vector2(44.0, 27.0)
var health := 50.0
var alive := true
var worth: float = 1.0
## Young this mouse still carries. They are swallowed or reach the cheese with it, or run free when it is killed.
var young_count: int = 0
## Walking speed of its young once they run free, compared with its own.
@export var young_speed_mult: float = 1.25
## The level this mouse runs on. `Map._add_mouse` sets it.
var map_ref: Map = null
enum State {READY, GRABBED, CHEESE, DEAD}
var state: int = State.READY
var damage_multiplier: float = 1.0
var mark_timer: float = 0.0
var stun_timer: float = 0.0
## Remaining duration (seconds) while fur entangles this mouse's legs.
var entangle_timer: float = 0.0
## Movement speed multiplier while entangled (0.70 = 70% move speed).
var entangle_speed_mult: float = 1.0
var _fur_tangle_sprite: Sprite2D = null
var _armor: MouseArmor = null
var tail_rot: Transform2D = Transform2D.IDENTITY
@onready var el_tail_follow: PathFollow2D = $TailFollow

var rng: RandomNumberGenerator = Global.rng

func _ready() -> void:
	health = max_health
	start_walking()
	update_scale()
	if starting_armor > 0:
		set_armor(starting_armor)
#	calculate_worth()
	ini_offsets()
	if Global.DEBUG_MOUSE:
		print("mouse ready with %s health and %s speed" % [health, speed])

## Returns what sets this mouse apart from others, as in `GameData.MOUSE_ANSWERS`.
func get_kind() -> String:
	if starting_armor > 0:
		return "armor"
	if max_health <= YOUNG_HEALTH:
		return "tiny"
	return "big" if max_health >= BIG_HEALTH else "regular"

func get_bullet_target() -> Vector2:
	return $BulletTarget.global_position

func end() -> void:
	alive = false
	queue_free()
	el_tail_follow.queue_free()

func start_walking() -> void:
	$AnimationPlayer.play("walk", 0, get_walk_anim_speed())

## Playback speed of the `walk` animation: slower while entangled, frozen while stunned.
func get_walk_anim_speed() -> float:
	return 0.0 if is_stunned() else 1.4 * get_move_speed_mult()

func ini_offsets() -> void:
#	h_offset = rng.randf_range(-OFFSET_RANGE, OFFSET_RANGE) * 2
	v_offset = rng.randf_range(-OFFSET_RANGE, OFFSET_RANGE)
	remove_child(el_tail_follow)
	get_parent().add_child(el_tail_follow)
	el_tail_follow.h_offset = h_offset
	el_tail_follow.v_offset = v_offset
	tail_rot = $Sprite2D/SpriteTail.global_transform

func update_worth(hp: float) -> void:
	worth = calculate_worth(hp)

static func calculate_worth(hp: float) -> float:
	# 40hp is 2 coins, 125hp is 3 coins, 245 is 4 coins
	var w: float = 1.0 + floor(pow(hp, 0.6) / 9.0)
	if hp <= 8.0:
		w = 0.2
	return w

## Returns the combined worth of the young this mouse still carries.
func get_young_worth() -> float:
	return young_count * calculate_worth(YOUNG_HEALTH)

## Hands over up to `count` of the young still carried and returns how many that were.
func take_young(count: int) -> int:
	var taken: int = mini(count, young_count)
	young_count -= taken
	_sync_young_visual()
	return taken

## Hook to redraw carried young after `young_count` changes.
func _sync_young_visual() -> void:
	pass

## Moves this mouse and its tail to `distance` pixels along the road.
func place_at(distance: float) -> void:
	t = maxf(distance, 0.0)
	progress = t
	el_tail_follow.progress = progress - 50.0

## Throws this mouse `distance` pixels back along the road, unless it is underground.
func push_back(distance: float) -> void:
	if !is_burrowed():
		place_at(t - distance)

func show_target_index(should_show: bool, index: String = '') -> void:
#	if !Global.DEBUG: return
	$TargetIndexLabel.visible = should_show
	$TargetIndexLabel.text = index

func _physics_process(delta: float) -> void:
	if !is_ready():
		return
	if mark_timer > 0.0:
		mark_timer = maxf(0.0, mark_timer - delta)
		if mark_timer <= 0.0:
			damage_multiplier = 1.0
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
		if stun_timer <= 0.0 and $AnimationPlayer.current_animation == "walk":
			_refresh_walk_anim_speed()
	if entangle_timer > 0.0:
		entangle_timer = maxf(0.0, entangle_timer - delta)
		if entangle_timer <= 0.0:
			entangle_speed_mult = 1.0
			_sync_entangle_visual()
			_on_entangle_changed(false)
			if $AnimationPlayer.current_animation == "walk":
				_refresh_walk_anim_speed()
	# if I got to the end of the map
	if progress_ratio >= 1.0:
		state = State.CHEESE
		emit_signal("cheese")
		end()
		return
	update_tail_rot(delta)
	if stun_timer <= 0.0:
		var before: float = progress
		update_offset(delta)
		if map_ref != null:
			map_ref.trip_traps(self, before, progress)

func update_offset(delta: float) -> void:
	if $AnimationPlayer.current_animation != "walk":
		return
	@warning_ignore("unused_variable")
	var final_speed: float = speed
	if $AnimationPlayer.current_animation_position < 0.125:
		final_speed = speed * 4.0
	else:
		final_speed = speed * 0.25
#	t += delta * final_speed
	t += delta * speed * get_move_speed_mult()
	progress = t
	el_tail_follow.progress = progress - 50.0

func update_tail_rot(delta: float) -> void:
	if progress < 50.0:
		tail_rot = $Sprite2D/TailRot.global_transform
		return
#	var tail_rot = Vector2(500,300)
	var tail_loc: Vector2 = el_tail_follow.global_position
	$Sprite2D/TailRot.look_at(tail_loc)
	$Sprite2D/TailRot.rotation_degrees += 180
#	$Sprite/SpriteTail.look_at(tail_loc)
#	tail_rot = lerp(tail_rot, $Sprite/TailRot.global_rotation, delta * 10)
	tail_rot = $Sprite2D/SpriteTail.get_global_transform()
	tail_rot = tail_rot.interpolate_with($Sprite2D/TailRot.get_global_transform(), delta * 12)
#	tail_rot = $Sprite/TailRot.get_global_transform()
#	$Sprite/SpriteTail.rotation_degrees += 180
	$Sprite2D/SpriteTail.global_rotation = tail_rot.get_rotation()
#	$Turret.global_transform = $Turret.global_transform.interpolate_with(target_tran, turn_speed * get_physics_process_delta_time())

func update_scale() -> void:
	var size: float = 0.5 + pow(health, 0.75) * 0.02
	size = min(size, 1.7)
	scale = Vector2(size, size)

func is_ready() -> bool:
	return state == State.READY

func is_grabbed() -> bool:
	return state == State.GRABBED

## Returns true while this mouse is hidden underground.
func is_burrowed() -> bool:
	return false

## Returns true while this mouse is off the ground, mid-hop.
func is_airborne() -> bool:
	return false

## Returns true while this mouse can step on something lying on the road.
func is_on_ground() -> bool:
	return alive and is_ready() and !is_burrowed() and !is_airborne()

## Returns false for mice too big for a Fat Cat, who bites those instead.
func can_be_swallowed() -> bool:
	return true

## Returns true while movement is paused by a brief stun.
func is_stunned() -> bool:
	return stun_timer > 0.0

## Returns true while fur entangles this mouse's legs.
func is_entangled() -> bool:
	return entangle_timer > 0.0

## Returns the active walk-speed multiplier (1.0 normally, e.g. 0.70 while entangled).
func get_move_speed_mult() -> float:
	return entangle_speed_mult if entangle_timer > 0.0 else 1.0

## Entangles the mouse's legs with fur, slowing movement to `speed_mult` for `duration` seconds.
func apply_entangle(speed_mult: float = 0.70, duration: float = 3.5) -> void:
	if !alive or !is_ready() or duration <= 0.0:
		return
	var was_entangled: bool = is_entangled()
	var clamped_mult: float = clampf(speed_mult, 0.1, 1.0)
	if was_entangled:
		entangle_speed_mult = minf(entangle_speed_mult, clamped_mult)
	else:
		entangle_speed_mult = clamped_mult
	entangle_timer = maxf(entangle_timer, duration)
	_sync_entangle_visual()
	if !was_entangled:
		_on_entangle_changed(true)
	if $AnimationPlayer.current_animation == "walk":
		_refresh_walk_anim_speed()

## Updates the active `walk` animation playback rate to match current entangle speed without resetting phase.
func _refresh_walk_anim_speed() -> void:
	var pos: float = $AnimationPlayer.current_animation_position
	$AnimationPlayer.play("walk", 0, get_walk_anim_speed())
	$AnimationPlayer.seek(pos, true)

## Clears any active fur entanglement immediately.
func clear_entangle() -> void:
	var was_entangled: bool = is_entangled()
	entangle_timer = 0.0
	entangle_speed_mult = 1.0
	_sync_entangle_visual()
	if was_entangled:
		_on_entangle_changed(false)

## Hook invoked when entanglement state transitions on or off.
func _on_entangle_changed(_entangled: bool) -> void:
	pass

## Shows or hides the tangled-fur wrap overlay on the mouse's legs/body.
func _sync_entangle_visual() -> void:
	var should_show: bool = is_entangled() and alive and is_ready() and !is_burrowed()
	if should_show and _fur_tangle_sprite == null:
		_fur_tangle_sprite = Sprite2D.new()
		_fur_tangle_sprite.name = "FurTangle"
		_fur_tangle_sprite.texture = FUR_TANGLE_TEX
		_fur_tangle_sprite.position = Vector2(12.0, 0.0)
		_fur_tangle_sprite.scale = Vector2(0.74, 0.74)
		_fur_tangle_sprite.z_index = 2
		_fur_tangle_sprite.modulate = Color(1.0, 1.0, 1.0, 0.88)
		$Sprite2D.add_child(_fur_tangle_sprite)
	if _fur_tangle_sprite != null:
		_fur_tangle_sprite.visible = should_show

## Attaches or updates reusable pangolin-scale armor on this rat with `scale_count` scales.
func set_armor(scale_count: int) -> void:
	var clamped: int = maxi(scale_count, 0)
	if clamped == 0 and _armor == null:
		return
	if _armor == null:
		var body_node: Sprite2D = get_node_or_null("Sprite2D/SpriteBody") as Sprite2D
		var mount: Node = body_node if body_node != null else $Sprite2D
		_armor = MOUSE_ARMOR_SCENE.instantiate() as MouseArmor
		_armor.name = "MouseArmor"
		mount.add_child(_armor)
		_armor.configure_for_body(body_node, armor_offset, armor_size)
	_armor.set_scales(clamped)

## Returns true while this rat still has at least one pangolin armor scale intact.
func has_armor() -> bool:
	return _armor != null and _armor.has_armor()

## Returns the number of remaining pangolin armor scales on this rat.
func get_armor_scales() -> int:
	return _armor.scales if _armor != null else 0

## Returns the initial/maximum pangolin armor scale count applied to this rat.
func get_max_armor_scales() -> int:
	return _armor.max_scales if _armor != null else 0

## Consumes one armor scale in response to a damaging hit; returns true if armor absorbed the blow.
func absorb_armor_hit(attacker: Node2D = null) -> bool:
	if !has_armor():
		return false
	_armor.consume_scale(attacker, false)
	return true

## Removes one armor scale for a Fat Cat melee bite and returns a detached scale sprite for its paw.
func pop_armor_scale_for_grab(attacker: Node2D = null) -> Sprite2D:
	if !has_armor():
		return null
	return _armor.consume_scale(attacker, true)

## Returns whether an incoming bullet or cat slap can damage this mouse in its current state.
func can_be_hit_by(bullet: Node2D) -> bool:
	var hb: Variant = bullet.get("hits_burrowed")
	if is_burrowed() and !(hb is bool and hb):
		return false
	return true

## Pauses path movement for at least `duration` seconds.
func apply_stun(duration: float) -> void:
	stun_timer = maxf(stun_timer, duration)
	if $AnimationPlayer.current_animation == "walk":
		_refresh_walk_anim_speed()

## Marks the mouse so incoming damage is multiplied until `duration` expires.
func apply_mark(mult: float, duration: float) -> void:
	damage_multiplier = maxf(damage_multiplier, mult)
	mark_timer = maxf(mark_timer, duration)

## Reveals a burrowed mouse; returns true only if this call transitioned it out of a burrow.
func reveal(_duration: float = 5.5, _permanent: bool = false) -> bool:
	return false

## Hook run right before incoming damage is applied on a valid hit.
func _pre_hit(bullet: Node2D, _was_burrowed: bool) -> void:
	var ent_dur_val: Variant = bullet.get("entangle_duration")
	if ent_dur_val != null and float(ent_dur_val) > 0.0:
		var ent_mult_val: Variant = bullet.get("entangle_speed_mult")
		var ent_mult: float = float(ent_mult_val) if ent_mult_val != null else 0.70
		apply_entangle(ent_mult, float(ent_dur_val))

## Computes effective damage from a hit without mutating the projectile.
func _compute_incoming_damage(bullet: Node2D, _was_burrowed: bool) -> float:
	return _get_hit_damage(bullet) * damage_multiplier

## Damage of a Bullet, or of a Cat hitting with its own teeth and any Diva bonus.
func _get_hit_damage(bullet: Node2D) -> float:
	return (bullet as Cat).get_damage() if bullet is Cat else float(bullet.get("damage"))

## Takes a hit from a Bullet or a Cat slap; both expose a `damage` value.
## Any positive incoming damage first removes a single pangolin armor scale before affecting health.
func on_hit(bullet: Node2D) -> void:
	if !alive or !is_ready() or !can_be_hit_by(bullet):
		return
	var was_burrowed: bool = is_burrowed()
	_pre_hit(bullet, was_burrowed)
	var incoming_damage: float = _compute_incoming_damage(bullet, was_burrowed)
	if incoming_damage > 0.0 and has_armor():
		absorb_armor_hit(bullet)
		return
	health -= incoming_damage
#	$Audio.play()
	# if the hit killed me, die
	if health <= 0 and alive:
		health = 0
		alive = false
		state = State.DEAD
		clear_entangle()
		emit_signal("killed")
		Sfx.play_in_crowd($AudioDie, &"mouse_die")
		$AnimationPlayer.play("dying")
		var vel: Vector2 = Vector2(1, 0).rotated(bullet.rotation - rotation)
		vel = vel.normalized()
		vel *= randf_range(60.0, 140.0)
		var death_tween: Tween = create_tween().set_parallel(true)
		death_tween.tween_property($Sprite2D, "rotation_degrees", $Sprite2D.rotation_degrees + randf_range(-190.0, 190.0), 0.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		death_tween.tween_property($Sprite2D, "position", $Sprite2D.position + vel, 0.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		await $AnimationPlayer.animation_finished
		end()
	else:
		update_scale()
		_on_hurt()

## Staggers for a moment after a hit that did not kill.
func _on_hurt() -> void:
	$AnimationPlayer.play("gethit")
	await $AnimationPlayer.animation_finished
	if alive and is_ready():
		start_walking()

func on_get_grabbed(_cat: Node2D) -> void:
#	print('%s grabbed by %s' % [name, cat.name])
	state = State.GRABBED
	clear_entangle()
	$AnimationPlayer.play("grabbed")
	emit_signal("killed")

func on_finished_eaten() -> void:
	end()
