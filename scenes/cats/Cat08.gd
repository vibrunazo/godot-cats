@icon("res://assets/cat08.png")
extends Cat

class_name Cat8

## Diva Cat (Gata Diva): does not attack. Cats standing inside her range circle attack faster and get
## over frights sooner. Two Divas do not add up on the same cat. While she is frightened herself,
## nobody is cheered. High Note adds a song that freezes every mouse she can reach.

const RING_TEX: Texture2D = preload("res://assets/shockwave.png")
const NOTE_TEX: Texture2D = preload("res://assets/music_note.png")
const RING_COLOR: Color = Color(1.0, 0.62, 0.9, 0.85)

## Percentage taken off the cooldown of cheered cats.
@export var cheer_cooldown: float = 25.0
## Percentage added to the damage of cheered cats.
@export var cheer_damage: float = 0.0
## Fright duration of cheered cats, compared with other cats.
@export var cheer_fright: float = 0.5

## Seconds each High Note freezes mice for. Zero until the upgrade is bought.
var note_freeze: float = 0.0
## Armor scales each High Note breaks on every mouse it reaches.
var note_scales: int = 0
var _note_timer: float = 0.0


## Shows what she gives her neighbors, since she deals no damage herself.
func get_stats_text() -> String:
	return tr('cat_stats_cheer') % [int(cheer_cooldown), int(cheer_damage), aggro_range / 200.0]


## Returns true when `cat` stands close enough to hear her.
func can_cheer(cat: Cat) -> bool:
	return cat != self and global_position.distance_to(cat.global_position) <= aggro_range


func cheer_neighbors(cats: Array[Cat]) -> void:
	if is_scared():
		return
	for cat: Cat in cats:
		if can_cheer(cat):
			cat.take_cheer(1.0 - cheer_cooldown / 100.0, 1.0 + cheer_damage / 100.0, cheer_fright)


func _on_fright_changed() -> void:
	map_ref.refresh_cheers()


## She keeps track of the mice in range for her song, but picks no target.
func search_new_target() -> void:
	_prune_aggro_list()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if note_freeze <= 0.0 or !is_ready() or is_scared():
		return
	_note_timer = maxf(0.0, _note_timer - delta)
	if _note_timer <= 0.0 and !get_audience().is_empty():
		sing()


## Returns the mice in range that can hear her. Burrowed mice cannot.
func get_audience() -> Array[Mouse]:
	_prune_aggro_list()
	var audience: Array[Mouse] = []
	for m: Mouse in aggro_list:
		if can_target_mouse(m):
			audience.append(m)
	return audience


## Sings the High Note: freezes the audience and, once upgraded, breaks armor scales.
func sing() -> void:
	_note_timer = get_cooldown()
	for m: Mouse in get_audience():
		m.apply_stun(note_freeze)
		for i: int in range(note_scales):
			m.absorb_armor_hit(self)
	$AudioShoot.pitch_scale = randf_range(0.97, 1.04)
	$AudioShoot.play()
	_show_song()


func _show_song() -> void:
	var ring: Sprite2D = Sprite2D.new()
	ring.texture = RING_TEX
	ring.modulate = RING_COLOR
	ring.scale = Vector2(0.2, 0.2)
	add_child(ring)
	var full: float = aggro_range * 2.0 / RING_TEX.get_width()
	var wave: Tween = ring.create_tween()
	wave.tween_property(ring, "scale", Vector2(full, full), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	wave.parallel().tween_property(ring, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	wave.tween_callback(ring.queue_free)
	for i: int in range(6):
		var note: Sprite2D = Sprite2D.new()
		note.texture = NOTE_TEX
		note.z_index = 12
		note.scale = Vector2(0.5, 0.5)
		add_child(note)
		var way: Vector2 = Vector2.UP.rotated(TAU * i / 6.0)
		var rise: Tween = note.create_tween()
		rise.tween_property(note, "position", way * aggro_range * 0.7, 0.9).from(way * 40.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rise.parallel().tween_property(note, "modulate:a", 0.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
		rise.tween_callback(note.queue_free)
	var head: Tween = create_tween()
	head.tween_property($Turret/SpriteRoot, "scale", Vector2(1.16, 1.16), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	head.tween_property($Turret/SpriteRoot, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_QUAD)


## Encore upgrade: her voice carries further, `value` in centimeters.
func up_encore(value: float = 35.0) -> void:
	up_range(value)
	map_ref.refresh_cheers()


## Standing Ovation upgrade: cheered cats also hit harder, `value` in percent.
func up_ovation(value: float = 30.0) -> void:
	cheer_damage += value
	map_ref.refresh_cheers()


## High Note upgrade: every `period` seconds she freezes the mice in range for `freeze` seconds.
func up_high_note(period: float = 9.0, freeze: float = 1.5) -> void:
	cooldown = period
	note_freeze = freeze


## Shattering Note upgrade: the note also breaks `value` armor scales on each mouse.
func up_shatter(value: int = 1) -> void:
	note_scales += value
