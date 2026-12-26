@icon("res://assets/mouse02_body.png")
extends Mouse

class_name MouseBurrow

## Burrowing rodent enemy that tunnels underground until flushed out by a Detective Cat.
## While burrowed, non-detecting cats ignore it and regular/AoE projectiles pass harmlessly overhead.

@export var start_burrowed: bool = true
@export var reburrow_delay: float = 5.5
@export var burrow_speed_mult: float = 1.15

var burrowed: bool = true
var _surface_timer: float = 0.0
var _permanently_exposed: bool = false
var _reveal_flash_timer: float = 0.0

@onready var el_mound: Sprite2D = $Sprite2D/SpriteMound
@onready var el_body: Sprite2D = $Sprite2D/SpriteBody
@onready var el_tail: Sprite2D = $Sprite2D/SpriteTail
@onready var el_dirt_particles: CPUParticles2D = $DirtParticles
@onready var el_dirt_burst: CPUParticles2D = $DirtBurst
@onready var el_reveal_icon: Sprite2D = $RevealIcon


func _ready() -> void:
	super._ready()
	burrowed = start_burrowed
	_sync_burrow_visuals()


## Returns true while this rodent is actively tunneling underground.
func is_burrowed() -> bool:
	return burrowed


## Keeps burrowing rodents sleeker and less swollen with high HP than regular mice.
func update_scale() -> void:
	var s: float = clampf(0.65 + pow(health, 0.7) * 0.015, 0.65, 1.35)
	scale = Vector2(s, s)


## Moves slightly faster while safely underground, then returns to normal (or entangled) speed when exposed.
func update_offset(delta: float) -> void:
	if $AnimationPlayer.current_animation != "walk":
		return
	var eff_speed: float = speed * (burrow_speed_mult if burrowed else get_move_speed_mult())
	t += delta * eff_speed
	progress = t
	el_tail_follow.progress = progress - 50.0


## Flushes the rodent out of its tunnel for `duration` seconds (or permanently).
## Returns true only if this call transitioned it from burrowed to exposed.
func reveal(duration: float = 5.5, permanent: bool = false) -> bool:
	if !alive or !is_ready():
		return false
	if permanent:
		_permanently_exposed = true
	_surface_timer = maxf(_surface_timer, duration)
	if burrowed:
		burrowed = false
		_sync_burrow_visuals()
		apply_stun(0.35)
		_reveal_flash_timer = 1.0
		el_dirt_burst.restart()
		_play_dig(1.0)
		el_body.scale = Vector2(0.55, 0.55)
		var pop_tween: Tween = create_tween()
		pop_tween.tween_property(el_body, "scale", Vector2(1.2, 1.2), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop_tween.tween_property(el_body, "scale", Vector2.ONE, 0.12)
		emit_signal("burrowed_changed", false)
		return true
	return false


func _reburrow() -> void:
	if !alive or !is_ready() or _permanently_exposed or burrowed:
		return
	burrowed = true
	clear_entangle()
	_reveal_flash_timer = 0.0
	_sync_burrow_visuals()
	el_dirt_burst.restart()
	_play_dig(0.75)
	emit_signal("burrowed_changed", true)


## Dirt flies as he comes out, and with a lower `pitch` as he digs back in.
func _play_dig(pitch: float) -> void:
	$AudioDig.pitch_scale = pitch * randf_range(0.92, 1.1)
	Sfx.play_in_crowd($AudioDig, &"dig")


func _sync_burrow_visuals() -> void:
	el_mound.visible = burrowed
	el_body.visible = !burrowed
	el_tail.visible = !burrowed
	el_dirt_particles.emitting = burrowed and is_ready()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if !alive or !is_ready():
		return
	if burrowed:
		el_mound.position.y = sin(t * 0.45) * 2.0
	elif !_permanently_exposed:
		_surface_timer -= delta
		if _surface_timer <= 0.0:
			_reburrow()
	if _reveal_flash_timer > 0.0:
		_reveal_flash_timer = maxf(0.0, _reveal_flash_timer - delta)
	el_reveal_icon.visible = (_reveal_flash_timer > 0.0 or mark_timer > 0.0)
	if el_reveal_icon.visible:
		el_reveal_icon.global_rotation = 0.0


## Applies reveal, entangle, and vulnerability mark properties from incoming shots before damage.
func _pre_hit(bullet: Node2D, was_burrowed: bool) -> void:
	super._pre_hit(bullet, was_burrowed)
	var rev_flag: Variant = bullet.get("reveals_burrowed")
	if rev_flag is bool and rev_flag:
		var rev_dur_val: Variant = bullet.get("reveal_duration")
		var rev_dur: float = float(rev_dur_val) if rev_dur_val != null else reburrow_delay
		if rev_dur <= 0.0:
			rev_dur = reburrow_delay
		var rev_perm_val: Variant = bullet.get("reveal_permanent")
		var rev_perm: bool = rev_perm_val is bool and rev_perm_val
		reveal(rev_dur, rev_perm)
	var m_mult: Variant = bullet.get("mark_mult")
	if m_mult != null and float(m_mult) > 1.0:
		var m_dur_val: Variant = bullet.get("mark_duration")
		var m_dur: float = float(m_dur_val) if m_dur_val != null else 0.0
		apply_mark(float(m_mult), m_dur)


## Applies flush bonus when hitting an unrevealed burrower or exposed bonus when already surfaced.
func _compute_incoming_damage(bullet: Node2D, was_burrowed: bool) -> float:
	var mult: float = damage_multiplier
	if was_burrowed:
		var b_mult: Variant = bullet.get("burrow_bonus_mult")
		if b_mult != null:
			mult *= float(b_mult)
	else:
		var e_mult: Variant = bullet.get("exposed_bonus_mult")
		if e_mult != null:
			mult *= float(e_mult)
	return _get_hit_damage(bullet) * mult


## Ensures grabbed rodents pop out of any mound cleanly when eaten by a Fat Cat.
func on_get_grabbed(cat: Node2D) -> void:
	burrowed = false
	_reveal_flash_timer = 0.0
	_sync_burrow_visuals()
	el_reveal_icon.visible = false
	super.on_get_grabbed(cat)


func get_kind() -> String:
	return "burrow"
