@icon("res://assets/pangolin_scale.png")
extends Node2D

class_name MouseArmor

## Reusable pangolin-scale armor component that can be attached to any `Mouse`
## (regular, burrowing, kangaroo, or future rat types).
##
## Displays overlapping, tail-pointing pangolin scales shingled across the rat's
## back. Any incoming damaging hit (or Fat Cat melee bite) removes exactly one
## scale before the rat's health can take damage.

signal armor_changed(current_scales: int, max_scales: int)
signal scale_broken(remaining_scales: int)
signal armor_depleted

const SCALE_TEX_PRIMARY: Texture2D = preload("res://assets/pangolin_scale.png")
const SCALE_TEX_ALT: Texture2D = preload("res://assets/pangolin_scale_alt.png")
const SCALE_BREAK_SFX: Array[AudioStream] = [
	preload("res://assets/audio/scale_break_1.wav"),
	preload("res://assets/audio/scale_break_2.wav"),
	preload("res://assets/audio/scale_break_3.wav"),
]
const MAX_VISIBLE_SCALES: int = 15

## Elliptical back area (length x width in parent sprite pixels) covered by shingled scales.
@export var armor_size: Vector2 = Vector2(36.0, 30.0)
## Current remaining scale count.
var scales: int = 0
## Starting/maximum scale count set on this armor.
var max_scales: int = 0

var _scales_root: Node2D = null
var _scale_sprites: Array[Sprite2D] = []
var _audio_break: AudioStreamPlayer = null
var _flash_tween: Tween = null


func _ready() -> void:
	_ensure_nodes()
	if scales > 0 and _scale_sprites.is_empty():
		_rebuild_visuals()


func _ensure_nodes() -> void:
	if _scales_root == null:
		_scales_root = Node2D.new()
		_scales_root.name = "ScalesRoot"
		add_child(_scales_root)
	if _audio_break == null:
		_audio_break = AudioStreamPlayer.new()
		_audio_break.name = "AudioScaleBreak"
		_audio_break.max_polyphony = 2
		_audio_break.volume_db = -4.0
		_audio_break.bus = &"sfx"
		add_child(_audio_break)


## Positions and sizes this armor component relative to a rat's `SpriteBody` node.
func configure_for_body(body_sprite: Sprite2D, offset_from_center: Vector2, back_size: Vector2) -> void:
	var base_center: Vector2 = body_sprite.offset if body_sprite != null else Vector2.ZERO
	position = base_center + offset_from_center
	armor_size = back_size
	z_index = 1
	if scales > 0:
		_rebuild_visuals()


## Returns true while at least one pangolin scale remains intact.
func has_armor() -> bool:
	return scales > 0


## Sets the armor to `scale_count` intact pangolin scales and builds its shingled plate layout.
func set_scales(scale_count: int) -> void:
	_ensure_nodes()
	var clamped: int = maxi(scale_count, 0)
	max_scales = clamped
	scales = clamped
	_rebuild_visuals()
	armor_changed.emit(scales, max_scales)


## Removes one pangolin scale from the armor.
## When `detach_for_grab` is true (Fat Cat bite), returns a detached `Sprite2D` scale for the cat's paw;
## otherwise spawns a tumbling flying scale FX in world space and returns null.
func consume_scale(attacker: Node2D = null, detach_for_grab: bool = false) -> Sprite2D:
	if scales <= 0:
		return null
	_ensure_nodes()
	scales -= 1
	_play_break_sfx()
	_flash_armor()

	var popped_sprite: Sprite2D = null
	var spawn_xform: Transform2D = global_transform
	var pop_tex: Texture2D = SCALE_TEX_PRIMARY
	var pop_local_scale: Vector2 = Vector2(0.38, 0.38)

	if !_scale_sprites.is_empty():
		var top_idx: int = _scale_sprites.size() - 1
		var top_sprite: Sprite2D = _scale_sprites[top_idx]
		spawn_xform = top_sprite.global_transform
		if top_sprite.texture != null:
			pop_tex = top_sprite.texture
		pop_local_scale = top_sprite.scale
		if scales < _scale_sprites.size():
			_scale_sprites.pop_back()
			popped_sprite = top_sprite
			popped_sprite.queue_free()

	var grabbed_node: Sprite2D = null
	if detach_for_grab:
		grabbed_node = Sprite2D.new()
		grabbed_node.name = "GrabbedPangolinScale"
		grabbed_node.texture = pop_tex
		grabbed_node.scale = Vector2(0.55, 0.55)
		grabbed_node.z_index = 12
	else:
		_spawn_flying_scale(pop_tex, spawn_xform, attacker)

	scale_broken.emit(scales)
	armor_changed.emit(scales, max_scales)
	if scales <= 0:
		armor_depleted.emit()
	return grabbed_node


## Computes strict alternating-parity pangolin row counts (rear to front) so every
## consecutive row interlocks in a regular hexagonal/brick-bond lattice with zero gaps.
static func _compute_row_layout(visible_count: int) -> Array[int]:
	match visible_count:
		1:
			return [1]
		2:
			return [1, 1]
		3:
			return [1, 2]
		4:
			return [1, 2, 1]
		5:
			return [2, 3]
		6:
			return [1, 2, 3]
		7:
			return [2, 3, 2]
		8:
			return [1, 2, 3, 2]
		9:
			return [1, 2, 3, 2, 1]
		10:
			return [2, 3, 2, 3]
		11:
			return [1, 2, 3, 2, 3]
		12:
			return [2, 3, 2, 3, 2]
		13:
			return [1, 2, 3, 2, 3, 2]
		14:
			return [2, 3, 4, 3, 2]
		_:
			return [2, 3, 2, 3, 2, 3]


func _rebuild_visuals() -> void:
	_ensure_nodes()
	for s: Sprite2D in _scale_sprites:
		if is_instance_valid(s):
			s.queue_free()
	_scale_sprites.clear()

	if scales <= 0:
		visible = false
		return
	visible = true

	var vis_count: int = mini(scales, MAX_VISIBLE_SCALES)
	var rows: Array[int] = _compute_row_layout(vis_count)
	var row_count: int = rows.size()
	var max_cols: int = 1
	for c: int in rows:
		if c > max_cols:
			max_cols = c

	# Regular hexagonal / brick-bond lattice constants in 64x64 texture pixels:
	# - All scales share uniform orientation (pointing straight backward -X, rotation=0) and size.
	# - Consecutive rows alternate odd/even count so every forward tip nests cleanly
	#   in the V-notch between the two scales behind it, matching real pangolin scales.
	const TEX_SPAN_X: float = 54.0
	const TEX_SPAN_Y: float = 52.0
	const STEP_X: float = 23.0
	const STEP_Y: float = 36.0

	var grid_span_x: float = float(row_count - 1) * STEP_X + TEX_SPAN_X
	var grid_span_y: float = float(max_cols - 1) * STEP_Y + TEX_SPAN_Y
	var plate_scale: float = clampf(
		minf(armor_size.x / grid_span_x, armor_size.y / grid_span_y),
		0.17,
		0.33
	)
	var pitch_x: float = STEP_X * plate_scale
	var pitch_y: float = STEP_Y * plate_scale

	# Rear rows (r=0, -X toward tail) are added first so front rows (+X toward head)
	# neatly overlap the bases of the rows behind them. Within each row, outer flank
	# scales are added before center dorsal scales so the spine ridge sits cleanly on top.
	for r: int in range(row_count):
		var cols: int = rows[r]
		var u: float = 0.5 if row_count == 1 else float(r) / float(row_count - 1)
		var row_x: float = (float(r) - float(row_count - 1) * 0.5) * pitch_x
		var row_tint: Color = Color(0.88, 0.86, 0.83, 1.0).lerp(Color(1.03, 1.01, 0.99, 1.0), u)

		# Order column indices outside-in so dorsal center scales layer on top of side flanks.
		var col_order: Array[int] = []
		var left_i: int = 0
		var right_i: int = cols - 1
		while left_i < right_i:
			col_order.append(left_i)
			col_order.append(right_i)
			left_i += 1
			right_i -= 1
		if left_i == right_i:
			col_order.append(left_i)

		for k: int in col_order:
			var sp: Sprite2D = Sprite2D.new()
			sp.name = "Scale_%d_%d" % [r, k]
			sp.texture = SCALE_TEX_PRIMARY
			sp.modulate = row_tint
			var y_pos: float = (float(k) - float(cols - 1) * 0.5) * pitch_y
			sp.position = Vector2(row_x, y_pos)
			sp.rotation = 0.0
			sp.scale = Vector2(plate_scale, plate_scale)
			_scales_root.add_child(sp)
			_scale_sprites.append(sp)


func _play_break_sfx() -> void:
	if _audio_break == null or !is_inside_tree():
		return
	_audio_break.stream = SCALE_BREAK_SFX.pick_random()
	_audio_break.pitch_scale = randf_range(0.9, 1.15)
	Sfx.play_in_crowd(_audio_break, &"scale_break")


func _flash_armor() -> void:
	if _scales_root == null or !is_inside_tree():
		return
	if _flash_tween != null and _flash_tween.is_running():
		_flash_tween.kill()
	_scales_root.modulate = Color(1.5, 1.4, 1.2, 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_scales_root, "modulate", Color.WHITE, 0.14)


func _spawn_flying_scale(tex: Texture2D, spawn_xform: Transform2D, attacker: Node2D) -> void:
	if !is_inside_tree():
		return
	var host: Node = get_tree().current_scene
	if host == null:
		return
	var actors: Node = host.get_node_or_null("Actors")
	var parent_node: Node = actors if actors != null else host

	var shard: Sprite2D = Sprite2D.new()
	shard.name = "BrokenPangolinScale"
	shard.texture = tex
	shard.z_index = 20
	parent_node.add_child(shard)
	shard.global_position = spawn_xform.origin
	shard.global_rotation = spawn_xform.get_rotation()
	var g_scale: Vector2 = spawn_xform.get_scale()
	shard.scale = Vector2(maxf(absf(g_scale.x), 0.28), maxf(absf(g_scale.y), 0.28))

	var dir: Vector2 = Vector2.RIGHT.rotated(randf_range(0.0, TAU))
	if attacker != null and is_instance_valid(attacker):
		var away: Vector2 = spawn_xform.origin - attacker.global_position
		if away.length_squared() > 1.0:
			dir = away.normalized().rotated(randf_range(-0.85, 0.85))
	var target_pos: Vector2 = spawn_xform.origin + dir * randf_range(30.0, 56.0)
	var spin_rad: float = randf_range(-5.5, 5.5)

	var tw: Tween = shard.create_tween().set_parallel(true)
	tw.tween_property(shard, "global_position", target_pos, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(shard, "rotation", shard.rotation + spin_rad, 0.38)
	tw.tween_property(shard, "scale", shard.scale * 1.18, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(shard, "modulate:a", 0.0, 0.22).set_delay(0.16)
	tw.chain().tween_callback(shard.queue_free)
