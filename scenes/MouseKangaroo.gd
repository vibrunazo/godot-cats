@icon("res://assets/mouse03_body.png")
extends Mouse

class_name MouseKangaroo

## Fast-moving kangaroo mouse (jerboa) that bounds rapidly along the path in
## alternating lateral hops driven by the `kangaroo/hop` animation on
## `AnimationPlayer`, with screen-up lift correction, segmented waving tail,
## ground shadow, and landing dust.

const HOP_ANIM_NAME: StringName = &"kangaroo/hop"
const TAIL_BASE_X: float = 5.5

@export var hop_period: float = 0.40
@export var airborne_ratio: float = 0.78
@export var hop_speed_mult: float = 2.15
@export var max_effective_speed: float = 215.0
@export var lateral_hop_range: float = 18.0
@export var tail_segments: int = 10
@export var tail_wave_speed: float = 15.0
@export var tail_wave_amp_deg: float = 28.0
@export var tail_whip_strength: float = 0.20

var _hop_phase: float = 0.0
var _hop_from_v: float = 0.0
var _hop_to_v: float = 0.0
var _hop_side: float = 1.0
var _was_airborne: bool = false
var _base_body_pos: Vector2 = Vector2(-1.5, 0.0)
var _base_tail_pos: Vector2 = Vector2(-1.5, 0.0)
var _base_leg_top_pos: Vector2 = Vector2(4.0, -7.0)
var _base_leg_bot_pos: Vector2 = Vector2(4.0, 7.0)
var _hop_anim_length: float = 0.40
var _tail_wave_time: float = 0.0
var _tail_sway: float = 0.0
var _prev_v_offset: float = 0.0
var _tail_points: PackedVector2Array = PackedVector2Array()

@onready var el_body: Sprite2D = $Sprite2D/SpriteBody
@onready var el_tail: Sprite2D = $Sprite2D/SpriteTail
@onready var el_tail_mesh: Polygon2D = $Sprite2D/SpriteTail/TailMesh
@onready var el_shadow: Sprite2D = $Sprite2D/SpriteShadow
@onready var el_leg_top: Sprite2D = $Sprite2D/SpriteLegTop
@onready var el_leg_bot: Sprite2D = $Sprite2D/SpriteLegBot
@onready var el_anim: AnimationPlayer = $AnimationPlayer
@onready var el_landing_dust: CPUParticles2D = $LandingDust


func _ready() -> void:
	armor_offset = Vector2(-9.0, 0.0)
	armor_size = Vector2(26.0, 19.0)
	_base_body_pos = el_body.position
	_base_tail_pos = el_tail.position
	_base_leg_top_pos = el_leg_top.position
	_base_leg_bot_pos = el_leg_bot.position
	if el_anim.has_animation(HOP_ANIM_NAME):
		_hop_anim_length = maxf(el_anim.get_animation(HOP_ANIM_NAME).length, 0.01)
	super._ready()
	_hop_from_v = v_offset
	_prev_v_offset = v_offset
	_hop_side = -1.0 if v_offset > 0.0 else 1.0
	_hop_to_v = _pick_next_lateral_offset()
	_hop_phase = rng.randf_range(0.0, 0.3)
	_tail_wave_time = rng.randf_range(0.0, TAU)
	_init_tail_mesh_topology()
	_apply_hop_visuals()
	_update_tail_mesh(0.0, false)


## Selects the kangaroo hop animation unless entangled, in which case it uses the regular mouse `walk` animation.
func start_walking() -> void:
	if is_entangled():
		_reset_hop_visuals()
		super.start_walking()
		return
	# a plain stop() rewinds the `gethit` animation to its red and squashed first frame, which hopping never changes back
	el_anim.stop(true)
	$Sprite2D.position = Vector2.ZERO
	$Sprite2D.scale = Vector2.ONE
	$Sprite2D.modulate = Color.WHITE
	if el_anim.has_animation(HOP_ANIM_NAME):
		el_anim.assigned_animation = HOP_ANIM_NAME
		el_anim.pause()


## Keeps kangaroo mice compact and agile rather than swelling huge with HP.
func update_scale() -> void:
	var s: float = clampf(0.64 + pow(health, 0.7) * 0.014, 0.64, 1.25)
	scale = Vector2(s, s)


## Returns true while mid-hop above the road (always false when fur entangles its legs).
func is_airborne() -> bool:
	return is_ready() and !is_stunned() and !is_entangled() and _hop_phase < airborne_ratio


## Switches between regular grounded walking (while entangled) and hopping (once freed).
func _on_entangle_changed(entangled: bool) -> void:
	if !alive or !is_ready():
		return
	if entangled:
		_was_airborne = false
		_reset_hop_visuals()
		if !_is_playing_override_anim():
			super.start_walking()
	else:
		_hop_phase = 0.0
		_hop_from_v = v_offset
		_prev_v_offset = v_offset
		_hop_to_v = _pick_next_lateral_offset()
		_was_airborne = false
		if !_is_playing_override_anim():
			start_walking()
			_apply_hop_visuals()


## Returns normalized vertical hop height in [0.0, 1.0] for the current hop cycle.
func get_hop_arc() -> float:
	if !is_airborne():
		return 0.0
	var arc_u: float = clampf(_hop_phase / maxf(airborne_ratio, 0.01), 0.0, 1.0)
	return sin(arc_u * PI)


## Returns the lateral deflection (in pixels) of the tail tip from its straight centerline.
func get_tail_tip_deflection() -> float:
	if _tail_points.is_empty():
		return 0.0
	return _tail_points[_tail_points.size() - 1].y


func _pick_next_lateral_offset() -> float:
	return _hop_side * rng.randf_range(lateral_hop_range * 0.45, lateral_hop_range)


func _is_playing_override_anim() -> bool:
	var cur: String = el_anim.current_animation
	return el_anim.is_playing() and (cur == "gethit" or cur == "dying" or cur == "grabbed")


## Initializes the segmented ribbon UV coordinates and quad topology on `TailMesh`.
func _init_tail_mesh_topology() -> void:
	if el_tail_mesh == null or el_tail_mesh.texture == null:
		return
	var seg_count: int = clampi(tail_segments, 4, 24)
	var tex_size: Vector2 = el_tail_mesh.texture.get_size()
	var uv_arr: PackedVector2Array = PackedVector2Array()
	uv_arr.resize((seg_count + 1) * 2)
	for k: int in range(seg_count + 1):
		var u: float = float(k) / float(seg_count)
		var u_px: float = tex_size.x * (1.0 - u)
		uv_arr[k] = Vector2(u_px, 0.0)
		uv_arr[seg_count + 1 + k] = Vector2(u_px, tex_size.y)
	var quads: Array = []
	for k: int in range(seg_count):
		quads.append(PackedInt32Array([k, k + 1, seg_count + 1 + k + 1, seg_count + 1 + k]))
	el_tail_mesh.uv = uv_arr
	el_tail_mesh.polygons = quads


## Updates the segmented tail ribbon with a travelling S-curve wave and lateral hop whip.
func _update_tail_mesh(delta: float, flatten: bool = false) -> void:
	if el_tail_mesh == null or el_tail_mesh.texture == null:
		return
	var seg_count: int = clampi(tail_segments, 4, 24)
	var tex_size: Vector2 = el_tail_mesh.texture.get_size()
	var seg_len: float = tex_size.x / float(seg_count)
	var half_h: float = tex_size.y * 0.5
	var arc: float = get_hop_arc()

	if flatten:
		_tail_sway = 0.0
	elif delta > 0.0:
		_tail_wave_time += delta * tail_wave_speed * (0.75 + 0.65 * arc)
		var lat_vel: float = (v_offset - _prev_v_offset) / maxf(delta, 0.001)
		_prev_v_offset = v_offset
		var target_sway: float = clampf(-lat_vel * tail_whip_strength, -28.0, 28.0)
		_tail_sway = lerpf(_tail_sway, target_sway, clampf(delta * 10.0, 0.0, 1.0))

	_tail_points.resize(seg_count + 1)
	var cur_pos: Vector2 = Vector2(TAIL_BASE_X, 0.0)
	_tail_points[0] = cur_pos

	for k: int in range(seg_count):
		var u: float = float(k + 1) / float(seg_count)
		var seg_angle: float = 0.0
		if !flatten:
			var wave_deg: float = sin(_tail_wave_time - u * 4.2) * tail_wave_amp_deg * (0.55 + 0.75 * arc) * pow(u, 0.85)
			var sway_deg: float = _tail_sway * u * 0.45
			seg_angle = deg_to_rad(wave_deg + sway_deg)
		var step_dir: Vector2 = Vector2(-cos(seg_angle), sin(seg_angle))
		cur_pos += step_dir * seg_len
		_tail_points[k + 1] = cur_pos

	var verts: PackedVector2Array = PackedVector2Array()
	verts.resize((seg_count + 1) * 2)
	for k: int in range(seg_count + 1):
		var tangent: Vector2
		if k == 0:
			tangent = (_tail_points[1] - _tail_points[0]).normalized()
		elif k == seg_count:
			tangent = (_tail_points[k] - _tail_points[k - 1]).normalized()
		else:
			tangent = (_tail_points[k + 1] - _tail_points[k - 1]).normalized()
		var n_up: Vector2 = Vector2(-tangent.y, tangent.x)
		verts[k] = _tail_points[k] + n_up * half_h
		verts[seg_count + 1 + k] = _tail_points[k] - n_up * half_h

	el_tail_mesh.polygon = verts


## Advances rapid ballistic hops normally, or walks on the ground at regular entangled mouse speed while entangled.
func update_offset(delta: float) -> void:
	if !is_ready():
		return
	if is_entangled():
		el_shadow.visible = false
		if !_is_playing_override_anim() and el_anim.current_animation != "walk":
			_reset_hop_visuals()
			super.start_walking()
		super.update_offset(delta)
		return
	_hop_phase += delta / maxf(hop_period, 0.1)
	if _hop_phase >= 1.0:
		_hop_phase = fmod(_hop_phase, 1.0)
		_hop_from_v = v_offset
		_hop_side = -_hop_side
		_hop_to_v = _pick_next_lateral_offset()

	var speed_factor: float = 0.45
	if _hop_phase < airborne_ratio:
		var arc_u: float = _hop_phase / maxf(airborne_ratio, 0.01)
		var arc: float = sin(arc_u * PI)
		speed_factor = 0.7 + 1.15 * arc
		var smooth_u: float = arc_u * arc_u * (3.0 - 2.0 * arc_u)
		v_offset = lerpf(_hop_from_v, _hop_to_v, smooth_u)
		el_tail_follow.v_offset = v_offset
		_was_airborne = true
	else:
		if _was_airborne:
			_was_airborne = false
			el_landing_dust.restart()

	var base_eff: float = minf(speed * hop_speed_mult, max_effective_speed)
	t += delta * base_eff * speed_factor
	progress = t
	el_tail_follow.progress = progress - 50.0
	_apply_hop_visuals()
	_update_tail_mesh(delta, false)


## Samples `AnimationPlayer`'s `kangaroo/hop` track at the current hop phase while
## preserving `gethit` / `dying` / `grabbed` playback and screen-up jump lift on turns.
func _apply_hop_visuals() -> void:
	if _is_playing_override_anim():
		el_shadow.visible = is_ready()
		return
	if el_anim.has_animation(HOP_ANIM_NAME):
		if el_anim.assigned_animation != String(HOP_ANIM_NAME):
			el_anim.assigned_animation = HOP_ANIM_NAME
		el_anim.seek(_hop_phase * _hop_anim_length, true, true)

	var anim_lift_y: float = el_body.position.y - _base_body_pos.y
	if !is_zero_approx(rotation) and !is_zero_approx(anim_lift_y):
		var lift_correction: Vector2 = Vector2(0.0, anim_lift_y).rotated(-rotation) - Vector2(0.0, anim_lift_y)
		el_body.position += lift_correction
		el_tail.position += lift_correction
		el_leg_top.position += lift_correction
		el_leg_bot.position += lift_correction

	el_shadow.visible = is_ready()


func _reset_hop_visuals() -> void:
	el_body.position = _base_body_pos
	el_body.scale = Vector2.ONE
	el_tail.position = _base_tail_pos
	el_tail.scale = Vector2.ONE
	el_leg_top.position = _base_leg_top_pos
	el_leg_top.scale = Vector2.ONE
	el_leg_bot.position = _base_leg_bot_pos
	el_leg_bot.scale = Vector2.ONE
	el_shadow.scale = Vector2.ONE
	el_shadow.modulate = Color(1.0, 1.0, 1.0, 0.55)
	el_shadow.visible = false
	_update_tail_mesh(0.0, true)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if !alive or !is_ready():
		el_shadow.visible = false


## Resets hop transforms, tail wave, and ground shadow cleanly when grabbed by a Fat Cat.
func on_get_grabbed(cat: Node2D) -> void:
	_reset_hop_visuals()
	super.on_get_grabbed(cat)


func get_kind() -> String:
	return "kangaroo"
