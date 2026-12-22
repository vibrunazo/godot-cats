@icon("res://assets/cat06.png")
extends Cat

class_name Cat6

## Sniper Cat (Gata Atiradora): extreme-range single-target sharpshooter that
## defaults to targeting the highest-HP mouse on the map, paints her locked
## target with a red laser sight, and fires high-velocity sniper bolts.

## Brief stun duration (seconds) applied on impact once Magnum Round is unlocked.
@export var stun_duration: float = 0.0
## Backward path knockback distance (pixels) applied on impact once Magnum Round is unlocked.
@export var knockback_distance: float = 0.0
## Laser beam color while slewing toward a target.
@export var laser_color: Color = Color(1.0, 0.18, 0.18, 0.45)
## Laser beam color once locked cleanly onto the target.
@export var laser_lock_color: Color = Color(1.0, 0.12, 0.12, 0.85)
## Recoil kickback distance (pixels) on the held sniper rifle when firing.
@export var recoil_kick: float = 9.0
## Rifle offset in SpriteRoot space when aiming right (scope on outer -Y side).
@export var rifle_pos_right: Vector2 = Vector2(44.0, -24.0)
## Rifle offset in SpriteRoot space when aiming left (flip_v=true puts scope on screen-top +Y side).
@export var rifle_pos_left: Vector2 = Vector2(47.0, -29.0)
## Distance from rifle sprite center to muzzle exit along +X (60px * 0.78 scale).
@export var muzzle_forward_offset: float = 46.5

var _recoil_offset_x: float = 0.0
var _recoil_tween: Tween = null
var _flash_tween: Tween = null

@onready var el_laser: Line2D = get_node_or_null("LaserSight") as Line2D
@onready var el_target_reticle: Sprite2D = get_node_or_null("TargetReticle") as Sprite2D
@onready var el_rifle: Sprite2D = get_node_or_null("Turret/SpriteRoot/SniperRifle") as Sprite2D
@onready var el_muzzle_flash: Sprite2D = get_node_or_null("Turret/SpriteRoot/SpawnPosition/MuzzleFlash") as Sprite2D


func _ready() -> void:
	super._ready()
	bullet_scene = preload("res://scenes/BulletSniper.tscn")
	_sync_rifle_orientation()
	if el_muzzle_flash != null:
		el_muzzle_flash.visible = false
	_hide_laser()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_sync_rifle_orientation()
	_update_laser_sight(delta)


## Keeps the side-profile sniper rifle right-side-up (scope on top) regardless of aim hemisphere,
## while preserving exact muzzle alignment with SpawnPosition for the laser sight and sniper bolt.
func _sync_rifle_orientation() -> void:
	if el_rifle == null:
		return
	var facing_left: bool = cos($Turret.global_rotation) < 0.0
	el_rifle.flip_v = facing_left
	var rest_pos: Vector2 = rifle_pos_left if facing_left else rifle_pos_right
	el_rifle.position = rest_pos + Vector2(_recoil_offset_x, 0.0)
	if spawn_position != null:
		spawn_position.position = Vector2(rest_pos.x + muzzle_forward_offset, rest_pos.y)


## Updates the red laser sight line and target lock-on reticle while tracking a valid enemy.
func _update_laser_sight(delta: float) -> void:
	if el_laser == null:
		return
	if state == State.BUILDING or state == State.DELETED or !can_target_mouse(target):
		_hide_laser()
		return
	var muzzle_global: Vector2 = spawn_position.global_position
	var target_global: Vector2 = target.get_bullet_target()
	var dist: float = muzzle_global.distance_to(target_global)
	var to_target_angle: float = (target_global - muzzle_global).angle()
	var angle_diff: float = absf(angle_difference($Turret.global_rotation, to_target_angle))
	var is_locked: bool = angle_diff < 0.09
	var aim_dir: Vector2 = Vector2.RIGHT.rotated($Turret.global_rotation)
	var end_global: Vector2 = target_global if is_locked else muzzle_global + aim_dir * dist

	el_laser.visible = true
	el_laser.default_color = laser_lock_color if is_locked else laser_color
	el_laser.width = 2.2 if is_locked else 1.5
	el_laser.points = PackedVector2Array([to_local(muzzle_global), to_local(end_global)])

	if el_target_reticle != null:
		el_target_reticle.visible = is_locked
		if is_locked:
			el_target_reticle.global_position = target_global
			el_target_reticle.rotation += 1.4 * delta


## Hides the laser sight line and target reticle when idle or being placed.
func _hide_laser() -> void:
	if el_laser != null:
		el_laser.visible = false
	if el_target_reticle != null:
		el_target_reticle.visible = false


## Snaps aim onto the locked target before firing so long-range shots never fire off-axis.
func attack() -> void:
	if !can_target_mouse(target) or !is_ready():
		$Cooldown.stop()
		return
	$Turret.look_at(target.get_bullet_target())
	_sync_rifle_orientation()
	super.attack()


## Plays a crisp, high-pitched rifle crack instead of the default soft toy throw whoosh.
func play_whoosh() -> void:
	$AudioShoot.pitch_scale = randf_range(1.55, 1.75)
	$AudioShoot.play()


## Fires the sniper bolt from the barrel muzzle and triggers rifle recoil + muzzle flash.
func shoot() -> void:
	if can_target_mouse(target):
		$Turret.look_at(target.get_bullet_target())
	elif can_target_mouse(locked_target):
		$Turret.look_at(locked_target.get_bullet_target())
	_sync_rifle_orientation()
	super.shoot()
	_play_sniper_recoil()


## Configures sniper bullet origin (for tracer rendering) and Magnum stun/knockback properties.
func _configure_bullet(bullet: Bullet) -> void:
	var sniper_bullet: BulletSniper = bullet as BulletSniper
	if sniper_bullet == null:
		return
	sniper_bullet.set_origin(spawn_position.global_position)
	sniper_bullet.stun_duration = stun_duration
	sniper_bullet.knockback_distance = knockback_distance


## Animates sharp rifle kickback and a brief bright muzzle flash at the barrel tip.
func _play_sniper_recoil() -> void:
	if el_rifle != null:
		if _recoil_tween != null and _recoil_tween.is_valid():
			_recoil_tween.kill()
		_recoil_offset_x = -recoil_kick
		_sync_rifle_orientation()
		_recoil_tween = create_tween()
		_recoil_tween.tween_property(self, "_recoil_offset_x", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if el_muzzle_flash != null:
		if _flash_tween != null and _flash_tween.is_valid():
			_flash_tween.kill()
		el_muzzle_flash.visible = true
		el_muzzle_flash.scale = Vector2(0.75, 0.75)
		el_muzzle_flash.modulate = Color(1.0, 0.94, 0.65, 1.0)
		_flash_tween = create_tween().set_parallel(true)
		_flash_tween.tween_property(el_muzzle_flash, "scale", Vector2(1.25, 1.25), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_flash_tween.tween_property(el_muzzle_flash, "modulate:a", 0.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_flash_tween.chain().tween_callback(func() -> void:
			if is_instance_valid(el_muzzle_flash):
				el_muzzle_flash.visible = false
		)


## Re-evaluates the highest-HP threat in range whenever Sniper Cat finishes reloading.
func _on_Cooldown_timeout() -> void:
	super._on_Cooldown_timeout()
	if is_ready():
		search_new_target()


## Heavy Caliber upgrade: boosts single-target damage and extends sniper range.
func up_caliber(dmg_bonus: float = 45.0, range_cm: float = 100.0) -> void:
	up_damage(dmg_bonus)
	up_range(range_cm)


## Magnum Round upgrade: massive damage boost, faster bolt speed, and brief stun + knockback.
func up_magnum(dmg_bonus: float = 80.0) -> void:
	up_damage(dmg_bonus)
	shot_speed += 450
	stun_duration = 0.35
	knockback_distance = 26.0


## Tactical Scope upgrade: extends range substantially and speeds up reload cooldown.
func up_scope(range_cm: float = 120.0, cd_pct: float = 20.0) -> void:
	up_range(range_cm)
	up_cooldown(cd_pct)


## Rapid Bolt upgrade: speeds up reload cooldown further and adds extra bolt damage.
func up_bolt(cd_pct: float = 25.0, dmg_bonus: float = 35.0) -> void:
	up_cooldown(cd_pct)
	up_damage(dmg_bonus)
