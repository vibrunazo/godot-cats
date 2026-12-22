@icon("res://assets/cat04.png")
extends Cat

class_name Cat4

## Detective Cat with a monocle: detects burrowed rodents, flushes them to the surface,
## and can upgrade into an area-revealing monocle aura that amplifies team damage.

var reveal_duration: float = 5.5
var reveal_permanent: bool = false
var reveal_aoe_radius: float = 0.0
var burrow_bonus_mult: float = 2.0
var exposed_bonus_mult: float = 1.0
var mark_mult: float = 1.0
var mark_duration: float = 0.0
var passive_reveal_aura: bool = false
var _aura_tick: float = 0.0

@onready var el_aura_ring: Sprite2D = get_node_or_null("AuraRing") as Sprite2D


func _ready() -> void:
	super._ready()
	bullet_scene = preload("res://scenes/BulletGlint.tscn")
	_sync_aura_ring()


## Updates aggro radius and keeps the monocle aura ring aligned with detection range.
func update_range(new_range: float) -> void:
	super.update_range(new_range)
	_sync_aura_ring()


func _sync_aura_ring() -> void:
	if el_aura_ring == null:
		return
	el_aura_ring.visible = passive_reveal_aura and state != State.BUILDING
	var aura_scale: float = (aggro_range * 2.0) / SELECTION_SIZE
	el_aura_ring.scale = Vector2(aura_scale, aura_scale)


## Finishes placement and shows the monocle aura if already unlocked.
func done_building(new_cell: Vector2i = Vector2i(0, 0)) -> void:
	super.done_building(new_cell)
	_sync_aura_ring()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if !passive_reveal_aura or state == State.BUILDING or state == State.DELETED:
		return
	_aura_tick += delta
	if _aura_tick < 0.25:
		return
	_aura_tick = 0.0
	_prune_aggro_list()
	for m: Mouse in aggro_list:
		if !is_instance_valid(m) or !m.is_ready():
			continue
		if m.is_burrowed():
			m.reveal(10.0, true)
		if m is MouseBurrow and mark_mult > 1.0:
			m.apply_mark(mark_mult, mark_duration)


## Passes reveal, AoE flush, and mark settings onto each spawned BulletGlint.
func _configure_bullet(bullet: Bullet) -> void:
	var glint: BulletGlint = bullet as BulletGlint
	if glint == null:
		return
	glint.hits_burrowed = true
	glint.reveals_burrowed = true
	glint.reveal_duration = reveal_duration
	glint.reveal_permanent = reveal_permanent
	glint.reveal_aoe_radius = reveal_aoe_radius
	glint.burrow_bonus_mult = burrow_bonus_mult
	glint.exposed_bonus_mult = exposed_bonus_mult
	glint.mark_mult = mark_mult
	glint.mark_duration = mark_duration


## Lens upgrade: extends range and splashes clue-glint reveals around the hit point.
func up_lens(value: float = 35.0) -> void:
	up_range(value)
	reveal_aoe_radius = 110.0
	reveal_duration = 7.5


## Monocle upgrade: activates a passive detection aura that permanently exposes and marks burrowers.
func up_monocle(value: float = 35.0) -> void:
	up_range(25.0)
	passive_reveal_aura = true
	reveal_permanent = true
	mark_mult = 1.0 + value / 100.0
	mark_duration = 4.0
	_sync_aura_ring()


## Deduction upgrade: raises base damage and speeds up investigation cooldown.
func up_deduce(value: float = 15.0) -> void:
	up_damage(value)
	up_cooldown(20.0)


## Elementary upgrade: boosts damage further and deals 1.5x damage against exposed rodents.
func up_elementary(value: float = 20.0) -> void:
	up_damage(value)
	exposed_bonus_mult = 1.5
