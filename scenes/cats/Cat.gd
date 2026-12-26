@icon("res://assets/cat01.png")
extends Node2D

class_name Cat
@warning_ignore("unused_signal")
signal clicked
signal shot
signal cat_deselect
signal cat_select

var aggro_list: Array[Mouse] = []
var target: Mouse
var locked_target: Mouse
var grabbed_target: Mouse
var _grabbed_scale: Node2D = null
var bullet_scene: PackedScene = preload("res://scenes/BulletBasic.tscn")
enum FocusType {FURTHEST, HEALTH, BURROWED}
const FRIGHT_MARK_TEX: Texture2D = preload("res://assets/fright_mark.png")
const CHEER_NOTE_TEX: Texture2D = preload("res://assets/music_note.png")
#export var building = true
@export var selected: bool = true
@export var cat_name: String = "Cat1"
@export var damage: float = 10.0
@export var cooldown: float = 2.0
@export var aggro_range := 200.0
@export var shot_speed: int = 400
@export var turn_speed: float = 3.5
@export var attack_anim: String = "attack"
## Play the throw whoosh when the bullet leaves instead of when the attack starts (for wind-up anims).
@export var whoosh_on_shoot: bool = false
## Allows this cat to detect and target burrowed rodents.
@export var can_detect_burrowed: bool = false
# Meows every X shots
@export var meow_every: int = 0
@export var focus: FocusType = FocusType.FURTHEST
## Share of the coins spent on this cat that comes back when it is deleted.
@export_range(0.0, 1.0) var refund: float = 0.8
var total_cost: int = 10
@onready var spawn_position: Marker2D = $"%SpawnPosition"
@onready var bullet_sprite: Sprite2D = $"%SpawnPosition/BulletSprite"
@onready var el_UI: Control = $UIroot/UI
@onready var el_circle: Node2D = $SelectRoot/SelectionCircle
@onready var el_actions: Control = get_node("%CatActions")
@onready var el_up1_button: CircleButton = get_node("%CatActions").get_node("%UpButton")
@onready var el_up2_button: CircleButton = get_node("%CatActions").get_node("%Up2Button")
@onready var el_del_button: CircleButton = get_node("%CatActions").get_node("%DeleteButton")
@onready var buttons: Array[CircleButton] = [el_del_button, el_up1_button, el_up2_button]
@onready var el_grab_l: Marker2D = $"%grab_l"
@onready var el_cat_tooltip: Tooltip = $"%CatTooltip"
var SELECTION_SIZE := 400.0
var map_ref: Map = null
var cell_pos: Vector2i = Vector2i(0, 0)
enum State {BUILDING, READY, ATTACK, EAT, DELETED}
var state: int = State.BUILDING
## Bonuses from Divas nearby. Kept apart from `damage` and `cooldown`, which upgrades change in place,
## so they can come and go. `Map.refresh_cheers` sets them.
var cheer_cooldown_mult: float = 1.0
var cheer_damage_mult: float = 1.0
var cheer_fright_mult: float = 1.0
## Seconds left of the current fright. The cat does not attack until it runs out.
var fright_timer: float = 0.0
## Seconds left during which this cat cannot be scared again. Includes the fright itself.
var wary_timer: float = 0.0
var _fright_mark: Sprite2D = null
var _cheer_note: Sprite2D = null


func init(map_arg: Map) -> void:
	map_ref = map_arg

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	el_UI.visible = false
	$UIroot.visible = true
	$SelectRoot.visible = true
	$ClickArea.visible = true
	$AnimationPlayer.animation_started.connect(_on_animation_started)
	total_cost = int(map_ref.data[cat_name]['cost'])
	update_worth(total_cost)
#	var full_name = GameData.cat_data[cat_name].full_name
#	var description = GameData.cat_data[cat_name].description
#	el_cat_tooltip.set_label(full_name, description)
	if selected:
		update_range(aggro_range)
		el_circle.visible = true
	else:
		el_circle.visible = false
	if !is_building():
		done_building()
	else:
		$AudioSpawn.play()

func is_building() -> bool:
	return state == State.BUILDING
	
func is_ready() -> bool:
	return state == State.READY

func update_range(new_range: float) -> void:
	aggro_range = new_range
	$AggroRange/AggroShape.shape.radius = new_range
	var selection_scale: float = (aggro_range * 2.0) / SELECTION_SIZE
	$SelectRoot.scale = Vector2(selection_scale, selection_scale)
#	print("range is now %s. radius is %s" % [aggro_range, $AggroRange/AggroShape.shape.radius])
	
func done_building(new_cell: Vector2i = Vector2i(0, 0)) -> void:
	state = State.READY
	cell_pos = new_cell
	$AggroRange.monitoring = true
#	unselect()
	el_circle.visible = false
	$AnimationPlayer.play("idle")
	modulate = Color.WHITE
	adjust_UI()
	register_action_buttons()
	$AudioSpawn.play()
	$AudioGrass.play()
	search_new_target()

# adjust action buttons positions so they don't stay off screen 
# if the Cat is close to screen borders
# called when done building
func adjust_UI() -> void:
	var hbox: Control = el_actions.get_node("HBoxContainer")
	var margin_box: Control = el_actions.get_node("MarginContainer")
	# at left-most column
	if cell_pos.x == 0:
		el_actions.position.x += 200
		el_actions.pivot_offset.x -= 200
		hbox.pivot_offset.x -= 200
	# at right-most column
	if cell_pos.x == map_ref.max_cell_x:
		el_actions.position.x -= 200
		el_actions.pivot_offset.x += 200
		hbox.pivot_offset.x += 200
		margin_box.position.x -= 200
		# and not at the top
		if cell_pos.y != 0:
			margin_box.position.y -= 100
	# at the bottom
	if cell_pos.y == map_ref.max_cell_y:
		el_actions.position.y -= 250
		el_actions.pivot_offset.y += 250
		hbox.pivot_offset.y += 250
	# at bottom 3 rows
	if cell_pos.y > map_ref.max_cell_y - 3:
		el_cat_tooltip.position.x -= 350

func select() -> void:
	selected = true
	on_map_coins_changed(map_ref.coins)
	el_UI.visible = true
	update_aggro_labels()
	$AudioSpawn.play()
	if !is_building():
#		yield(get_tree().create_timer(0.5),"timeout")
		$UIAnimations.play("select", -1, 1 / Engine.time_scale)
		$UIroot/UI/CatActions/AnimationPlayer.play("start")
		el_circle.visible = true
#		show_cat_tooltip()
	
func deselect() -> void:
	selected = false
	$UIAnimations.play("deselect", -1, 2 / Engine.time_scale)
#	hide_cat_tooltip()
	if !Global.DEBUG: return
	_prune_aggro_list()
	for m: Mouse in aggro_list:
		m.show_target_index(false)

# updates the cat's tooltip
# with name, description and stats
func update_tooltip() -> void:
	var full_name: String = tr(GameData.cat_data[cat_name].full_name)
	var description: String = tr(GameData.cat_data[cat_name].description)
	description = get_stats_text()
	el_cat_tooltip.set_label(full_name, description)

## Stats shown when this cat is selected. Cats that do not attack override this.
func get_stats_text() -> String:
	return tr('cat_stats') % [get_damage_text(), aggro_range / 200.0, snappedf(get_cooldown(), 0.01)]

## Damage as shown in the stats tooltip. Cats that hit several times per attack override this.
func get_damage_text() -> String:
	return str(snappedf(get_damage(), 0.1))

## Damage per hit with any Diva bonus.
func get_damage() -> float:
	return damage * cheer_damage_mult

## Seconds between attacks with any Diva bonus.
func get_cooldown() -> float:
	return cooldown * cheer_cooldown_mult

## Drops every Diva bonus, before `Map.refresh_cheers` hands them out again.
func clear_cheer() -> void:
	cheer_cooldown_mult = 1.0
	cheer_damage_mult = 1.0
	cheer_fright_mult = 1.0

## Takes a Diva's bonuses. With several Divas nearby the best of each counts, so they do not stack.
func take_cheer(cooldown_mult: float, damage_mult: float, fright_mult: float) -> void:
	cheer_cooldown_mult = minf(cheer_cooldown_mult, cooldown_mult)
	cheer_damage_mult = maxf(cheer_damage_mult, damage_mult)
	cheer_fright_mult = minf(cheer_fright_mult, fright_mult)

func is_cheered() -> bool:
	return cheer_cooldown_mult < 1.0

## Hook for cats that give bonuses to others. `cats` holds every built cat.
func cheer_neighbors(_cats: Array[Cat]) -> void:
	pass

## Applies new bonuses to the timer, the stats text and the note shown beside a cheered cat.
func on_cheer_changed() -> void:
	$Cooldown.wait_time = get_cooldown()
	update_tooltip()
	if is_cheered() and _cheer_note == null:
		_cheer_note = Sprite2D.new()
		_cheer_note.name = "CheerNote"
		_cheer_note.texture = CHEER_NOTE_TEX
		_cheer_note.position = Vector2(42.0, -40.0)
		_cheer_note.scale = Vector2(0.55, 0.55)
		_cheer_note.z_index = 11
		add_child(_cheer_note)
		var bob: Tween = _cheer_note.create_tween().set_loops()
		bob.tween_property(_cheer_note, "position:y", -47.0, 0.45).set_trans(Tween.TRANS_SINE)
		bob.tween_property(_cheer_note, "position:y", -40.0, 0.45).set_trans(Tween.TRANS_SINE)
	if _cheer_note != null:
		_cheer_note.visible = is_cheered()

func is_scared() -> bool:
	return fright_timer > 0.0

## Returns true while an earlier fright still protects this cat from the next one.
func is_wary() -> bool:
	return wary_timer > 0.0

## Scares this cat for `duration` seconds: it leaps, drops its target and holds its attacks. For `wary`
## seconds after that it cannot be scared again. Returns false when the cat does not react, which
## includes a cat that is eating or asleep.
func scare(duration: float, wary: float) -> bool:
	if state != State.READY and state != State.ATTACK:
		return false
	if is_wary() or is_instance_valid(grabbed_target) or is_instance_valid(_grabbed_scale):
		return false
	fright_timer = duration * cheer_fright_mult
	wary_timer = fright_timer + wary
	target = null
	locked_target = null
	$Cooldown.paused = true
	$AnimationPlayer.play("RESET")
	$AnimationPlayer.advance(0.01)
	$AnimationPlayer.play("idle")
	_show_fright()
	_on_fright_changed()
	return true

## Hook invoked when a fright starts or ends.
func _on_fright_changed() -> void:
	pass

func _show_fright() -> void:
	$AudioFright.pitch_scale = randf_range(0.92, 1.12)
	$AudioFright.play()
	var leap: Tween = create_tween()
	leap.tween_property($Turret, "scale", Vector2(1.38, 1.38), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	leap.tween_property($Turret, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if _fright_mark == null:
		_fright_mark = Sprite2D.new()
		_fright_mark.name = "FrightMark"
		_fright_mark.texture = FRIGHT_MARK_TEX
		_fright_mark.position = Vector2(0.0, -66.0)
		_fright_mark.z_index = 12
		add_child(_fright_mark)
	_fright_mark.visible = true
	_fright_mark.scale = Vector2.ZERO
	leap.parallel().tween_property(_fright_mark, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Counts the fright down, trembling meanwhile, then lets the cat pick a target again.
func _update_fright(delta: float) -> void:
	wary_timer = maxf(0.0, wary_timer - delta)
	if !is_scared():
		return
	fright_timer = maxf(0.0, fright_timer - delta)
	if is_scared():
		$Turret/SpriteRoot.position = Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
		return
	$Turret/SpriteRoot.position = Vector2.ZERO
	_fright_mark.visible = false
	$Cooldown.paused = false
	_on_fright_changed()
	search_new_target()

# called by map when cat is clicked
func show_tooltip(duration: float = -1.0) -> void:
	update_tooltip()
	el_cat_tooltip.show_tooltip(duration)

func hide_tooltip() -> void:
	el_cat_tooltip.hide_tooltip()

# connects what each action button does
# based on this Cat's actions tree
# updates their tooltips
# called when done building
func register_action_buttons() -> void:
	var actions: Array[Node] = $Actions.get_children()
	var id: int = 0
	for b: CircleButton in buttons:
		var button: CircleButton = b
		var action: Action = actions[id] as Action
		button.connect("pressed", Callable(self, "action_pressed").bind(button))
		register_action_to_button(action, button)
		id += 1
	el_cat_tooltip.register_tooltip()
	update_tooltip()

## Writes the tooltips of this cat and its buttons, in the language of the game.
func describe() -> void:
	for button: CircleButton in buttons:
		if button.action != null:
			_describe_button(button)
	update_tooltip()

func _describe_button(button: CircleButton) -> void:
	button.el_tooltip.set_label(button.action.action_name, button.action.description)

func register_action_to_button(action: Action, button: CircleButton) -> void:
	button.action = action
	button.update_icon(action.icon, action.icon_size, action.icon_tint)
	if action.cost > 0:
		button.update_cost(action.cost)
	else:
		button.update_cost(-get_delete_coins())
	_describe_button(button)
	button.register_tooltip()

func update_aggro_labels() -> void:
	if !Global.DEBUG: return
	_prune_aggro_list()
	var i: int = 0
	for m: Mouse in aggro_list:
		m.show_target_index(true, str(i))
		i += 1

# delete action has been confirmed
func on_delete_confirm() -> void:
	map_ref.add_coins(get_delete_coins())
	map_ref.get_node("AudioSell").play()
	map_ref.remove_cat_at_cell(cell_pos)
	queue_free()
	state = State.DELETED

# upgrades range
# value in centimeters
# 220 pixels in game is 110 cm
func up_range(value: float) -> void:
	update_range(aggro_range + value * 2.0)

func up_damage(value: float) -> void:
	damage += value

# upgrades cooldown
# value in percentage,
# ie, value of 30 reduces cooldown by 30%
func up_cooldown(value: float) -> void:
	cooldown *= (1 - value / 100.0)
	$Cooldown.wait_time = get_cooldown()

# an action button was pressed (upgrade or delete)
# run common code between all actions
# action specific code is run in the end by the callv()
func action_pressed(button: CircleButton) -> void:
	var action: Action = button.action
	print('action pressed %s' % action)
	if Config.confirm:
		action_popup(action, button)
	else:
		on_action_confirm(action, button)

func action_popup(action: Action, button: CircleButton) -> void:
	var popup_scene: PackedScene = load("res://scenes/UI/CatDialog.tscn") as PackedScene
	var popup := popup_scene.instantiate() as CatDialog
	map_ref.get_node("UI/Tooltips").add_child(popup)
#	var full_name = tr(GameData.cat_data[cat_name].full_name)
#	popup.set_text(tr('menu_delete').format([full_name, get_delete_coins()]))
	popup.set_popup_title(tr(action.action_name))
	popup.set_popup_text(tr(action.description))
	popup.set_popup_icon(action.icon)
	emit_signal("cat_deselect")
	popup.connect("confirmed", Callable(self, "on_action_confirm").bind(action, button))
	# NOTE: Godot 3 Popup.popup_hide became Window.visibility_changed in Godot 4;
	# on_action_canceled ignores the shown notification and acts on hide.
	popup.connect("visibility_changed", Callable(self, "on_action_canceled").bind(popup))
	popup.popup_centered()

# action popup confirmed. Call method to apply upgrade
func on_action_confirm(action: Action, button: CircleButton) -> void:
	callv(action.method, action.binds)
	var cost: int = action.cost
	if map_ref.coins < cost || cost < 0:
		return
	map_ref.add_coins(-cost)
	map_ref.get_node("AudioUpgrade").play()
	add_worth(cost)
	var children: Array[Node] = action.get_children()
	print('children of %s are: %s' % [action, children])
	if children.size() > 0:
		register_action_to_button(children[0] as Action, button)
	else:
		button.hide()
	update_tooltip()

func _physics_process(delta: float) -> void:
	_update_fright(delta)
	if is_instance_valid(target):
		if !is_ready():
			follow_target()
		else:
			attack()

func follow_target() -> void:
	if !target or !is_instance_valid(target): return
	if !is_ready() and state != State.ATTACK: return
#	if state == State.EAT: return
	if !target.is_inside_tree() or !is_inside_tree(): return
	if !$Turret.is_inside_tree(): return
	turn_toward(target.global_position)

## Swings the cat round toward `pos`, as far as its turn speed allows in one physics frame.
func turn_toward(pos: Vector2) -> void:
	var target_vector: Vector2 = pos - global_position
	var target_rot: float = target_vector.angle()
	var target_tran: Transform2D = Transform2D(target_rot, $Turret.global_position)
	$Turret.global_transform = $Turret.global_transform.interpolate_with(target_tran, turn_speed * get_physics_process_delta_time())
#	$Turret.global_rotation = lerp($Turret.global_rotation, target_rot, 1.5 * get_physics_process_delta_time())
#	$Turret.look_at(pos)

func acquire_new_target(new_target: Mouse) -> void:
	if is_scared(): return
	target = new_target
	if !target.is_connected("killed", Callable(self, "_on_target_died")):
		target.connect("killed", Callable(self, "_on_target_died").bind(target))
	follow_target()
	if $Cooldown.time_left > 0:
		return
	attack()
	$Cooldown.stop()
	$Cooldown.start(get_cooldown())

## Removes any freed Mouse references from `aggro_list`.
func _prune_aggro_list() -> void:
	var i: int = aggro_list.size() - 1
	while i >= 0:
		if !is_instance_valid(aggro_list[i]):
			aggro_list.remove_at(i)
		i -= 1

## Returns true when `mouse` is ready and visible to this cat's detection rules.
func can_target_mouse(mouse: Variant) -> bool:
	if !is_instance_valid(mouse):
		return false
	var m: Mouse = mouse as Mouse
	if m == null or !m.is_ready():
		return false
	if m.is_burrowed() and !can_detect_burrowed:
		return false
	return true

func lose_aggro(mouse: Variant) -> void:
	aggro_list.erase(mouse)
	if is_instance_valid(mouse):
		var m: Mouse = mouse as Mouse
		if m != null:
			if m.is_connected("burrowed_changed", Callable(self, "_on_mouse_burrowed_changed")):
				m.disconnect("burrowed_changed", Callable(self, "_on_mouse_burrowed_changed"))
			if selected:
				m.show_target_index(false)
				update_aggro_labels()

func gain_aggro(mouse: Mouse) -> void:
	if !is_instance_valid(mouse) or !mouse.is_ready(): return
	if !aggro_list.has(mouse):
		aggro_list.append(mouse)
	if !mouse.is_connected("burrowed_changed", Callable(self, "_on_mouse_burrowed_changed")):
		mouse.connect("burrowed_changed", Callable(self, "_on_mouse_burrowed_changed").bind(mouse))
	if selected:
		update_aggro_labels()

func _on_mouse_burrowed_changed(is_burrowed: bool, mouse: Variant) -> void:
	if !is_instance_valid(mouse) or !aggro_list.has(mouse):
		_prune_aggro_list()
		return
	var m: Mouse = mouse as Mouse
	if m == null:
		return
	if is_burrowed:
		if !can_detect_burrowed and m == target:
			target = null
			search_new_target()
		elif can_detect_burrowed and focus == FocusType.BURROWED and (!is_instance_valid(target) or !target.is_burrowed()):
			search_new_target()
	else:
		if !is_instance_valid(target):
			search_new_target()

func _on_target_died(dead_mouse: Variant) -> void:
	lose_aggro(dead_mouse)
	if dead_mouse == target:
		target = null
	search_new_target()

func search_new_target() -> void:
	_prune_aggro_list()
	if aggro_list.size() == 0: return
	var best: Mouse = null
	if focus == FocusType.FURTHEST:
		best = search_furthest()
	elif focus == FocusType.HEALTH:
		best = search_health()
	elif focus == FocusType.BURROWED:
		best = search_burrowed()
	if best != null:
		acquire_new_target(best)

func search_furthest() -> Mouse:
	var best_score: float = -1.0
	var best: Mouse = null
	for m: Mouse in aggro_list:
		if !can_target_mouse(m): continue
		if m.progress > best_score:
			best_score = m.progress
			best = m
	return best

func search_health() -> Mouse:
	var best_score: float = -1.0
	var best: Mouse = null
	for m: Mouse in aggro_list:
		if !can_target_mouse(m): continue
		if m.health > best_score:
			best_score = m.health
			best = m
	return best

## Prioritizes the furthest burrowed mouse in range; falls back to the furthest valid mouse.
func search_burrowed() -> Mouse:
	var best_score: float = -1.0
	var best: Mouse = null
	for m: Mouse in aggro_list:
		if !can_target_mouse(m) or !m.is_burrowed(): continue
		if m.progress > best_score:
			best_score = m.progress
			best = m
	if best != null:
		return best
	return search_furthest()

func attack() -> void:
	if !can_target_mouse(target) or !is_ready():
		$Cooldown.stop()
		return
#	if is_instance_valid(locked_target) and locked_target.is_grabbed() and el_grab_l.get_child_count() > 0:
#		locked_target.on_finished_eaten()
	locked_target = target
	play_attack_anim()
	if !whoosh_on_shoot:
		play_whoosh()
	if meow_every > 0 and randi() % meow_every == 0:
		$AudioSpawn.play()

func play_whoosh() -> void:
	$AudioShoot.pitch_scale = randf_range(0.8, 1.2)
	$AudioShoot.play()

## Hook for cat subclasses to apply special projectile properties before launch.
func _configure_bullet(_bullet: Bullet) -> void:
	pass

# called by the attack animation when the bullet leaves the paw
func shoot() -> void:
	# wind-up animations (knock_over) shoot late, after the initial target may have changed or died
	if can_target_mouse(target):
		locked_target = target
	elif !can_target_mouse(locked_target):
		return
	if whoosh_on_shoot:
		play_whoosh()
	fire_bullet_at(locked_target)

## Launches one bullet at `mouse`, starting `side_offset` pixels to the side of the held bullet.
func fire_bullet_at(mouse: Mouse, side_offset: float = 0.0) -> void:
	var bullet := bullet_scene.instantiate() as Bullet
	map_ref.get_node("Actors").call_deferred("add_child", bullet)
	# from the held bullet sprite center, so a pushed cup leaves seamlessly from where it was pushed to
	bullet.position = bullet_sprite.to_global(bullet_sprite.offset) + Vector2(0.0, side_offset).rotated($Turret.global_rotation)
	bullet.global_rotation = $Turret.global_rotation
	var proj_sprite: Sprite2D = bullet.get_node_or_null("Sprite2D") as Sprite2D
	if proj_sprite != null:
		# Add only the held sprite's local animation twist so each bullet scene's baked forward rotation is preserved.
		proj_sprite.rotation += bullet_sprite.rotation
	bullet.damage = get_damage()
	bullet.speed = shot_speed
	_configure_bullet(bullet)
	bullet.set_target(mouse)
	emit_signal("shot", bullet)

func hit_target() -> void:
	if !can_target_mouse(locked_target):
		return
	locked_target.on_hit(self)

# grabs a target (or rips off and eats one pangolin armor scale if the rat is armored,
# or bites it when it is too big to swallow)
# called by the animation when it gets to the appropriate frame
func grab_target() -> void:
	if !can_target_mouse(locked_target):
		$Cooldown.stop()
		$Cooldown.start(0.8)
		$Cooldown.wait_time = get_cooldown()
#		search_new_target()
		return
	if locked_target.has_armor():
		if is_instance_valid(_grabbed_scale):
			_grabbed_scale.queue_free()
		_grabbed_scale = locked_target.pop_armor_scale_for_grab(self)
		if _grabbed_scale != null:
			el_grab_l.add_child(_grabbed_scale)
			_grabbed_scale.position = Vector2.ZERO
			_grabbed_scale.rotation = 0.0
		state = State.EAT
		target = null
		$AudioGrass.pitch_scale = 2.6
		$AudioGrass.play()
		return
	if !locked_target.can_be_swallowed():
		$AudioBite.play()
		map_ref.shake_for_hit(get_damage())
		hit_target()
		return
	if is_instance_valid(grabbed_target):
		grabbed_target.on_finished_eaten()
	state = State.EAT
	grabbed_target = locked_target
	var rot: float = locked_target.global_rotation
	locked_target.on_get_grabbed(self)
	locked_target.get_parent().remove_child(locked_target)
	el_grab_l.add_child(locked_target)
	locked_target.position = Vector2(0, 0)
	locked_target.global_rotation = rot
	target = null
	$AudioGrass.pitch_scale = 3.0
	$AudioGrass.play()

func play_attack_anim() -> void:
	follow_target()
	$AnimationPlayer.stop(true)
	$AnimationPlayer.play(attack_anim)
	state = State.ATTACK
	await $AnimationPlayer.animation_finished
	if is_instance_valid(grabbed_target) or is_instance_valid(_grabbed_scale):
		$AnimationPlayer.play("eat")
	else:
		$AnimationPlayer.play("idle")

func on_eat_finished() -> void:
	if is_instance_valid(grabbed_target):
		grabbed_target.on_finished_eaten()
	grabbed_target = null
	if is_instance_valid(_grabbed_scale):
		_grabbed_scale.queue_free()
	_grabbed_scale = null
	if !is_ready():
		$AnimationPlayer.play("sleeping")
		await get_tree().create_timer(0.35).timeout
		$AudioPurr.play()
	else:
		$AnimationPlayer.play("idle")

func _on_animation_started(anim_name: StringName) -> void:
	var eyes: Sprite2D = get_node_or_null("Turret/SpriteRoot/head/eyes") as Sprite2D
	var z: GPUParticles2D = get_node_or_null("Turret/SpriteRoot/head/ZParticles") as GPUParticles2D
	if anim_name == &"sleeping":
		if eyes != null:
			eyes.visible = false
		if z != null:
			z.emitting = true
	else:
		if eyes != null:
			eyes.visible = true
		if z != null:
			z.emitting = false

# updates how much the Cat is worth 
# based on the costs of all upgrades
# higher worth means more coins back when the Cat is deleted
func update_worth(new_worth: int) -> void:
	total_cost = new_worth
	el_del_button.update_cost(-get_delete_coins())

func add_worth(new_worth: int) -> void:
	update_worth(total_cost + new_worth)
	
# returns how many coins you'd get for deleting this cat
# increases as you get more upgrades
func get_delete_coins() -> int:
	return int(total_cost * refund)

func _on_AggroRange_area_entered(area: Area2D) -> void:
	var parent: Node = area.get_parent()
	if !is_instance_valid(parent) or !parent.is_in_group("mice"):
		return
	var mouse: Mouse = parent as Mouse
	if mouse == null:
		return
	gain_aggro(mouse)
	if !is_instance_valid(target):
		search_new_target()
	elif focus == FocusType.BURROWED and can_detect_burrowed and mouse.is_burrowed() and !target.is_burrowed():
		search_new_target()
#		acquire_new_target(mouse)
#	print(aggro_list)

func _on_AggroRange_area_exited(area: Area2D) -> void:
	var parent: Node = area.get_parent()
	if !is_instance_valid(parent) or !parent.is_in_group("mice"):
		_prune_aggro_list()
		return
	var mouse: Mouse = parent as Mouse
	lose_aggro(mouse)
	if mouse == target:
		target = null
		search_new_target()
	
#	print(aggro_list)


func _on_Cooldown_timeout() -> void:
	if $AnimationPlayer.current_animation == "sleeping":
		$AnimationPlayer.play("idle")
	state = State.READY
	if !is_instance_valid(target):
		search_new_target()
	if !is_instance_valid(target):
		$Cooldown.stop()
	$Cooldown.wait_time = get_cooldown()
#	print('cat cooldown up')

#func _on_up_pressed():
#	var cost = 5
#	if map_ref.coins < cost:
#		return
#	map_ref.add_coins(-cost)
#	add_worth(cost)
#	update_range(aggro_range + 20.0)
#
#func _on_up2_pressed():
#	var cost = 20
#	if map_ref.coins < cost:
#		return
#	map_ref.add_coins(-cost)
#	add_worth(cost)
#	damage += 10

func on_action_canceled(popup: CatDialog) -> void:
	if popup.visible:
		return
	popup.queue_free()
	call_deferred("try_reselect")

func try_reselect() -> void:
	if state == State.DELETED: return
	await get_tree().create_timer(0.1).timeout
#	print('trying to reselect when selected is %s' % map_ref.cat_selected)
	if !map_ref.cat_selected:
		emit_signal("cat_select")

func on_map_coins_changed(coins: float) -> void:
	el_up1_button.set_state_from_coins(coins)
	el_up2_button.set_state_from_coins(coins)
