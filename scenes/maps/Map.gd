extends Node2D

class_name Map

## Released young appear up to this many pixels behind their parent along the road.
const YOUNG_TRAIL: float = 60.0
## Traps keep this far from both ends of the road, in pixels.
const ROAD_END_MARGIN: float = 90.0
## Pixels between the road spots offered to traps.
const ROAD_SPOT_STEP: float = 8.0
## Road stretches closer together than this cross each other, since parallel ones are a whole cell apart.
const ROAD_CROSSING: float = 64.0
## Less than the smallest mouse worth (0.2), so float error cannot hold back a win.
const WORTH_TOLERANCE: float = 0.1

class WaveData:
	var start: float
	var spaws: int
	var cooldown: float

var el_path: Path2D
@onready var el_coins: Label = get_node("%CoinLabel")
@onready var el_cheese: Label = get_node("%CheeseLabel")
@onready var el_pause: PauseMenu = get_node("%PauseMenu")
@onready var el_report: JobReport = get_node("%JobReport")
@onready var el_time: Label = get_node("%TimeLabel")
@onready var el_lifebar: ProgressBar = get_node("%LifeBar")
@onready var el_mousebar: ProgressBar = get_node("%MouseBar")

var mouse_scene: PackedScene = preload("res://scenes/Mouse.tscn")
var data: Dictionary = GameData.cat_data
@onready var action_buttons: Array[Node] = get_tree().get_nodes_in_group("action_button")
var tooltips: Array[Tooltip] = []
var all_buttons: Array[CircleButton] = []
# the cat currently being built and dragged by the mouse
var cat_building: Cat = null
var cat_selected: Cat = null
@export var coins: float = 20.0
@export var life: float = 20.0
@onready var max_life: float = life
@export var max_cell_x: int = 10
@export var max_cell_y: int = 5
@export var size_curve: Curve
## Cats offered on this level, by `GameData.cat_data` key. Level 1 has the two base cats and each level adds one,
## in the order of the buttons in the build bar.
@export var available_cats: Array[String] = ["Cat1", "Cat2"]
#export var final_time := 500.0
#export var final_size := 1600.0
@export var wave_list := [
	{
		"start": 1,
		"spawns": 10,
		"cooldown": 4.0,
		"size_min": 50,
		"size_max": 80
	},
	{
		"start": 16,
		"spawns": 8,
		"cooldown": 0.08,
		"size_min": 2,
		"size_max": 2
	},
	{
		"start": 26,
		"spawns": 12,
		"cooldown": 0.05,
		"size_min": 2,
		"size_max": 2
	},
	{
		"start": 38,
		"spawns": 4,
		"cooldown": 5.0,
		"size_min": 180,
		"size_max": 240
	},
	{
		"start": 35,
		"spawns": 18,
		"cooldown": 0.1,
		"size_min": 2,
		"size_max": 2
	}
]
var wave_state_list := [
	{
		"spawned": 0,
		"timer": null
	}
]
var cats_dict: Dictionary = {
#	[0, 0]: "cat1",
#	[1, 2]: "cat2"
}
## Traps on the road or on their way to it, sorted by their distance along it.
var traps: Array[Mousetrap] = []
var spawn_max := 0
var total_worth: float = 0.0
var spawn_count := 0
var kill_count := 0
var kill_worth := 0.0
var stolen_count := 0
## Cheese taken so far by each kind of mouse, by `Mouse.get_kind`.
var stolen_by: Dictionary[String, float] = {}
var start_time := 0
var ellapsed := 0
var max_size := 30.0
var paused: bool = false
var won: bool = false
enum State {READY, OVER}
var state: int = State.READY

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
#	if Global.DEBUG_WIN:
#		Engine.time_scale = 4
	Engine.time_scale = 1
	start_time = Time.get_ticks_msec()
	el_path = $Path2D
	_hide_unavailable_cats()
	_describe_cats()
	for b: Node in action_buttons:
		var button: CircleButton = b as CircleButton
		button.focus_mode = Control.FOCUS_NONE
		var cat_data: Dictionary = data[button.name]
		var cost: int = cat_data.cost
		b.connect("pressed", Callable(self, "action_pressed").bind(b.get_name(), b))
		b.connect("button_up", Callable(self, "action_released").bind(b.get_name(), b))
		button.update_cost(cost)
		button.el_tooltip.button_height = button.custom_minimum_size.y
		button.register_tooltip()
	_setup_camera_and_bounds()
	_show_ground()
	ini_waves()
	update_coins()
	update_UI_mousebar()
	update_life()
	pause_game(false)
	play_music()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_describe_cats()
		for cat: Cat in get_cats():
			cat.describe()


## Writes the tooltips of the build buttons, in the language of the game.
func _describe_cats() -> void:
	for b: Node in action_buttons:
		var cat_data: Dictionary = data[b.name]
		(b as CircleButton).el_tooltip.set_label(cat_data.full_name, tr(cat_data.description))


## Keeps only the build buttons for `available_cats` and hides the rest.
func _hide_unavailable_cats() -> void:
	var offered: Array[Node] = []
	for b: Node in action_buttons:
		if available_cats.has(String(b.name)):
			offered.append(b)
		else:
			(b as CircleButton).visible = false
	action_buttons = offered


func _physics_process(_delta: float) -> void:
	if cat_building != null:
		cat_building.position = snap_to_grid(get_global_mouse_position())
		if can_build(get_global_mouse_position()):
			cat_building.modulate = Color.YELLOW#("ff55ff99")
		else:
			cat_building.modulate = Color.RED#("bbaa2222")

func ini_waves() -> void:
#	print('ini waves')
	spawn_max = 0
	var i: int = 0
	for wave: Dictionary in wave_list:
		var young: int = _get_wave_young(wave)
		spawn_max += wave.spawns * (1 + young)
		total_worth += wave.spawns * (Mouse.calculate_worth(wave.size_max) + young * Mouse.calculate_worth(Mouse.YOUNG_HEALTH))
		build_wave(wave, i)
		i += 1

## Returns how many young each mouse in `wave` carries: the wave's own `young` value, or its type's default.
func _get_wave_young(wave: Dictionary) -> int:
	return int(wave.get("young", GameData.get_mouse_young(str(wave.get("type", "regular")))))

func build_wave(wave: Dictionary, i: int) -> void:
#	print('building wave %s' % wave)

	var t: Timer = Timer.new()
	add_child(t)
	var wave_state: Dictionary = {
		"spawned": 0,
		"timer": t
	}
	if wave_state_list.size() > i:
		wave_state_list[i] = wave_state
	else:
		wave_state_list.append(wave_state)
	t.connect("timeout", Callable(self, "wave_timer_timeout").bind(i))
	await get_tree().create_timer(wave.start, false).timeout
	print('starting wave %s' % i)
	wave_timer_timeout(i)
	t.start(wave.cooldown)

func wave_timer_timeout(i: int) -> void:
	var wave: Dictionary = wave_list[i]
	var wave_state: Dictionary = wave_state_list[i]
	var mouse_type: String = str(wave.get("type", "regular"))
	var armor_scales: int = int(wave.get("armor", 0))
	spawn_new_mouse(wave.size_min, wave.size_max, mouse_type, armor_scales, _get_wave_young(wave))
	wave_state.spawned += 1
	var spawns_left: int = wave.spawns - wave_state.spawned
	if spawns_left == 0:
		var t: Timer = wave_state.timer
		t.stop()
		t.queue_free()
	if Global.DEBUG_WAVES:
		print('%s: wave %s spawned %s/%s' % [ellapsed, i, wave_state.spawned, wave.spawns])

func play_music() -> void:
	await get_tree().create_timer(0.4).timeout
	$AudioMusic.play()

func register_new_button(button: CircleButton) -> void:
	all_buttons.append(button)
	var _e: int = 0
	_e = button.connect("mouse_entered", Callable(self, "button_entered").bind(button))
	_e = button.connect("mouse_exited", Callable(self, "button_exited").bind(button))
	_e = button.connect("button_up", Callable(self, "hide_tooltip_on").bind(button))

# adds tooltip to array of tooltips so I can later hide all of them when one is shown
# changes tooltip's parent from the button and places it on the tooltip layer
func register_new_tooltip(tip: Tooltip) -> void:
	tooltips.append(tip)
	var is_hud_tooltip: bool = $UI.is_ancestor_of(tip)
	var pos: Vector2 = tip.get_global_transform().origin
	tip.get_parent().remove_child(tip)
	$UI/Tooltips.add_child(tip)
	if is_hud_tooltip:
		tip.set_global_position(pos)
	else:
		tip.set_world_anchor(pos)
		tip.set_global_position(get_viewport().get_canvas_transform() * pos)
	tip.registered = true
	tip.adjust_position()

func button_entered(button: CircleButton) -> void:
	if Config.confirm and button.confirm: return
	show_tooltip_on(button)

func button_exited(button: CircleButton) -> void:
	button.hide_tooltip()

# can be either a CircleButton or a Cat
func show_tooltip_on(button: Variant, duration: float = -1.0) -> void:
	for t: Tooltip in tooltips:
		t.hide()
	button.show_tooltip(duration)

# can eb either a CircleButton or a Cat
func hide_tooltip_on(button: Variant) -> void:
	button.hide_tooltip()

func action_pressed(cat_key: String, _button: CircleButton) -> void:
	if cat_building:
		return
	if coins < GameData.cat_data[cat_key]['cost']:
		return
	cat_building = GameData.get_cat_scene(cat_key).instantiate() as Cat
	cat_building.init(self)
	$Actors.add_child(cat_building)
	cat_building.position = snap_to_grid(get_global_mouse_position())
	cat_building.z_index = 10
#	if !DisplayServer.has_feature(DisplayServer.FEATURE_TOUCHSCREEN):
#		print('no touch')
#		return
#	show_tooltip_on(button)


func action_released(cat_key: String, _button: CircleButton) -> void:
	if cat_building:
		if can_build(cat_building.global_position):
			build_cat(cat_key)
		else:
			cancel_build()
		
func build_cat(cat_key: String) -> void:
	cat_building.position = snap_to_grid(cat_building.global_position)
	var cell_pos: Vector2i = $TileMap.local_to_map(cat_building.global_position)
	if cats_dict.get(cell_pos):
		print("already a cat at %s is %s" % [cell_pos, cats_dict.get(cell_pos)])
		cancel_build()
		return
	else:
#		print("building cat at %s" % cell_pos)
		cats_dict[cell_pos] = cat_building
	cat_building.z_index = 0
	
	cat_building.connect("cat_select", Callable(self, "select_cat").bind(cat_building))
	cat_building.connect("cat_deselect", Callable(self, "unselect_cat").bind(cat_building))
	cat_building.connect("clicked", Callable(self, "_on_cat_clicked").bind(cat_building))
	cat_building.connect("shot", Callable(self, "_on_cat_shoot"))
	cat_building.done_building(cell_pos)
	cat_building = null
	refresh_cheers()
	add_coins(-data[cat_key]['cost'])
	
func cancel_build() -> void:
	cat_building.queue_free()
	cat_building = null

## Returns the point of the road `at` pixels from its start, turned the way mice walk there.
func get_road_transform(at: float) -> Transform2D:
	return el_path.global_transform * el_path.curve.sample_baked_with_rotation(at)

## Returns the spots on the road within `reach` pixels of `center`, as distances from its start.
## Crossings are left out, since a trap lying there would only stop mice coming one way.
func get_road_spots(center: Vector2, reach: float) -> PackedFloat32Array:
	var spots: PackedFloat32Array = PackedFloat32Array()
	var length: float = el_path.curve.get_baked_length()
	var at: float = ROAD_END_MARGIN
	while at < length - ROAD_END_MARGIN:
		var point: Vector2 = get_road_transform(at).origin
		if point.distance_to(center) <= reach and !_is_crossing(at, point):
			spots.append(at)
		at += ROAD_SPOT_STEP
	return spots

## Returns true when another stretch of the road passes over `point`, which lies `at` pixels along it.
func _is_crossing(at: float, point: Vector2) -> bool:
	var other: float = 0.0
	while other < el_path.curve.get_baked_length():
		if absf(other - at) > ROAD_CROSSING * 2.0 and get_road_transform(other).origin.distance_to(point) < ROAD_CROSSING:
			return true
		other += ROAD_SPOT_STEP * 4.0
	return false

func add_trap(trap: Mousetrap) -> void:
	traps.append(trap)
	traps.sort_custom(func(a: Mousetrap, b: Mousetrap) -> bool: return a.distance < b.distance)

func remove_trap(trap: Mousetrap) -> void:
	traps.erase(trap)

## Returns how far the nearest trap lies from the spot `at` pixels along the road, or INF without traps.
func get_trap_gap(at: float) -> float:
	var gap: float = INF
	for trap: Mousetrap in traps:
		gap = minf(gap, absf(trap.distance - at))
	return gap

## Snaps the first trap whose bait the nose of `mouse` passed while it walked from `from` to `to`.
func trip_traps(mouse: Mouse, from: float, to: float) -> void:
	for trap: Mousetrap in traps:
		if trap.distance >= to + Mousetrap.NOSE_AHEAD:
			return
		if trap.distance >= from + Mousetrap.NOSE_AHEAD and trap.can_catch(mouse):
			trap.snap(mouse)
			return

## Returns the mice within `radius` pixels of `point`.
func get_mice_near(point: Vector2, radius: float) -> Array[Mouse]:
	var found: Array[Mouse] = []
	for node: Node in el_path.get_children():
		var mouse: Mouse = node as Mouse
		if mouse != null and mouse.is_ready() and mouse.global_position.distance_to(point) <= radius:
			found.append(mouse)
	return found

func remove_cat_at_cell(cell_pos: Vector2i) -> void:
	cats_dict[cell_pos] = null
	refresh_cheers()

## Returns every cat standing on the map, without the one still being placed.
func get_cats() -> Array[Cat]:
	var cats: Array[Cat] = []
	for cat: Variant in cats_dict.values():
		if is_instance_valid(cat):
			cats.append(cat as Cat)
	return cats

## Works out again which cats are cheered by a Diva. Called when a cat joins, leaves, or changes its cheer.
func refresh_cheers() -> void:
	var cats: Array[Cat] = get_cats()
	for cat: Cat in cats:
		cat.clear_cheer()
	for cat: Cat in cats:
		cat.cheer_neighbors(cats)
	for cat: Cat in cats:
		cat.on_cheer_changed()
	
#func is_paused() -> bool:
#	return get_tree().paused

func toggle_pause() -> void:
	if state != State.READY: return
	el_pause.toogle()
#	pause_game(!paused)

func pause_game(new_paused: bool) -> void:
	paused = new_paused
	el_pause.visible = paused
#	print("paused: %s" % paused)
#	get_tree().paused = new_paused
	el_pause.pause(paused)

func update_UI_time() -> void:
	el_time.text = str(ellapsed)#.pad_zeros(3)
#	el_mousebar.value = clamp(ellapsed, 0, 100)

func update_UI_mousebar() -> void:
	# kills needed to win, after killing this many, you can't lose anymore
#	var kills_needed = spawn_max - max_life + 1
	var kills_needed: float = total_worth - max_life + 1.0
	# how many mice left to kill to get to the kills needed to win
	var worth_left: float = max(kills_needed - kill_worth, 0.0)
	var value: float = 0.0
	if kills_needed > 0.0:
		value = ceil(100.0 * worth_left / kills_needed)
	el_mousebar.value = clamp(value, 0.0, 100.0)
#	if mouse_left == 0:
#		print('cannot lose anymore')
	var stolen: float = max_life - life
#	print("kill worth %s + stolen %s >= total worth %s (%s) and life %s, worth left: %s, worth needed: %s, value: %s" % [kill_worth, stolen, total_worth, (kill_worth + stolen >= total_worth),life, worth_left, kills_needed, value])
	if kill_worth + stolen >= total_worth - WORTH_TOLERANCE and life > 0:
		win()

## Ends the level as won. The result is saved at once, so closing the game during the pause before the menu keeps it.
func win() -> void:
	if won: return
	won = true
	Engine.time_scale = 1
	print('you win')
	var level: String = get_level_name()
	var stars: int = Progress.rate(life, max_life)
	# Only the first win brings in the next cat.
	var new_cat: String = GameData.get_next_cat(level) if Progress.get_stars(level) == 0 else ""
	Progress.record_win(level, stars)
	await get_tree().create_timer(2).timeout
	if life == max_life:
		print("Puurfect!")
	state = State.OVER
	el_report.show_won(level, stars, life, max_life, new_cat)
	
## Name of this level in `GameData.LEVELS`.
func get_level_name() -> String:
	return scene_file_path.get_file().get_basename()

func add_life(ammount: float) -> void:
	life += ammount
	life = max(0, life)
	update_life()
	
func update_life() -> void:
	el_cheese.text = "%s" % int(life)
	el_lifebar.value = life * 100 / max_life
	if life == 0:
		game_over()
	
## Ends the level as lost. Mice that arrive after that change nothing.
func game_over() -> void:
	if state == State.OVER: return
	state = State.OVER
	Engine.time_scale = 1
	el_report.show_lost(get_level_name(), 1.0 - el_mousebar.value / 100.0, get_main_thief(), available_cats)

## Returns the kind of mouse that took the most cheese, or an empty text when none did.
func get_main_thief() -> String:
	var worst: String = ""
	for kind: String in stolen_by:
		if worst.is_empty() or stolen_by[kind] > stolen_by[worst]:
			worst = kind
	return worst

func add_coins(ammount: float) -> void:
	coins += ammount
	update_coins()

func update_coins() -> void:
	el_coins.text = "$%s" % int(floor(coins))
	for b: Node in action_buttons:
		var button: CircleButton = b as CircleButton
		button.set_state_from_coins(coins)
	if is_instance_valid(cat_selected):
		cat_selected.on_map_coins_changed(coins)
	
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		toggle_pause()
		get_viewport().set_input_as_handled()
		return
	var is_pointer_release: bool = (
		(event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not event.is_pressed() and event.device != -1)
		or (event is InputEventScreenTouch and not event.is_pressed())
	)
	if is_pointer_release:
		var world_pos: Vector2 = get_global_mouse_position()
		if event is InputEventScreenTouch:
			world_pos = get_canvas_transform().affine_inverse() * (event as InputEventScreenTouch).position
		if get_cat_at(world_pos) == cat_selected:
			return
		if is_instance_valid(cat_selected):
			unselect_cat(cat_selected)


## Configures camera bounds and radial border sizing to match map grid extents.
func _setup_camera_and_bounds() -> void:
	var map_w: float = maxf(1664.0, float(max_cell_x + 3) * 128.0)
	var map_h: float = maxf(768.0, float(max_cell_y + 1) * 128.0)
	if $Camera3D.has_method("set_bounds"):
		$Camera3D.set_bounds(Rect2(0.0, 0.0, map_w, map_h))
	_update_bg_radial(map_w, map_h)


## A level with a picture of its meadow on `Ground` shows that, with the road and the grass along it from `Road`, and keeps the
## tiles only to tell where the road runs. Levels without one draw the tiles.
func _show_ground() -> void:
	if $Ground.texture == null:
		return
	$TileMap.hide()
	$TileRoad.hide()


## Resizes `bg-radial` vignette and out-of-bounds margin masks to cover `(map_w, map_h)`.
func _update_bg_radial(map_w: float, map_h: float) -> void:
	var bg_root: Node = get_node_or_null("bg-radial")
	if bg_root == null:
		return
	var vignette: Control = bg_root.get_node_or_null("TextureRect") as Control
	if vignette != null:
		vignette.set_anchors_preset(Control.PRESET_TOP_LEFT)
		vignette.position = Vector2.ZERO
		vignette.size = Vector2(map_w, map_h)
	var border_right: Control = bg_root.get_node_or_null("TextureRect2") as Control
	if border_right != null:
		border_right.position = Vector2(map_w, 0.0)
		border_right.size = Vector2(448.0, map_h + 1280.0)
	var border_bottom: Control = bg_root.get_node_or_null("TextureRect3") as Control
	if border_bottom != null:
		border_bottom.position = Vector2(0.0, map_h)
		border_bottom.size = Vector2(map_w, 1280.0)
	var border_left: Control = bg_root.get_node_or_null("TextureRect4") as Control
	if border_left != null:
		border_left.position = Vector2(-448.0, 0.0)
		border_left.size = Vector2(448.0, map_h + 1280.0)
	var border_top: Control = bg_root.get_node_or_null("TextureRect5") as Control
	if border_top != null:
		border_top.position = Vector2(-448.0, -384.0)
		border_top.size = Vector2(map_w + 896.0, 384.0)

func snap_to_grid(pos: Vector2) -> Vector2:
	# NOTE: Godot 4 map_to_local already returns the cell center
	# (Godot 3 map_to_world returned the corner, hence the old +64).
	var map_position: Vector2i = $TileMap.local_to_map(pos)
	return $TileMap.map_to_local(map_position)

func can_build(pos: Vector2) -> bool:
	var cell_pos: Vector2i = $TileMap.local_to_map(pos)
	var id: int = $TileRoad.get_cell_source_id(0, cell_pos)
	
	if id == 0 : return false
	if $TileScenery.is_solid(cell_pos): return false
	if cats_dict.get(cell_pos): return false
	if !is_inside_map(cell_pos): return false
	return true

# returns the cat located at given global mouse position
func get_cat_at(pos: Vector2) -> Cat:
	var cell_pos: Vector2i = $TileMap.local_to_map(pos)
	return cats_dict.get(cell_pos) as Cat

func is_inside_map(cell_pos: Vector2i) -> bool:
	var x1: int = 0
	var y1: int = 0
	var x2: int = max_cell_x
	var y2: int = max_cell_y
	if cell_pos.x < x1 or cell_pos.x > x2: return false
	if cell_pos.y < y1 or cell_pos.y > y2: return false
	return true

func spawn_new_mouse(s1: float = 30.0, s2: float = 60.0, mouse_type: String = "regular", armor_scales: int = 0, young: int = 0) -> void:
	if (spawn_count >= spawn_max): 
		$SpawnTimer.stop()
		return
	var scene: PackedScene = GameData.get_mouse_scene(mouse_type) if mouse_type != "regular" else mouse_scene
	var mouse: Mouse = scene.instantiate() as Mouse
	mouse.position = Vector2(0, 0)
	mouse.starting_armor = maxi(armor_scales, 0)
	mouse.young_count = maxi(young, 0)
	
	var min_size: float = s1
#	max_size = min_size + pow(ellapsed, 2.0) * 0.0100
#	var interp = size_curve.interpolate(ellapsed / final_time)
#	max_size = min_size + interp * (final_size - min_size)
#	print('ellpased: %s, interp: %s, maxsize: %s' % [ellapsed, interp, max_size])
	if Global.DEBUG_WIN:
		max_size = 40
	max_size = s2
	var h: float = randf_range(min_size, max_size)
	# makes it exponential distribution, so big sizes are more rare, 
	# while keeping same min and max sizes
	h = min_size + pow(h, 4) * (min_size + max_size) / pow(max_size + min_size, 4)
	mouse.max_health = h
	
	var min_speed: int = 35
	var max_speed: float = min(110.0, min_speed + ellapsed * 0.155)
	var s: float = randf_range(min_speed, max_speed)
	s = min_speed + pow(s, 3) * (min_speed + max_speed) / pow(min_speed + max_speed, 3)
	mouse.speed = s
	mouse.update_worth(s2)
	_add_mouse(mouse)

## Puts a mouse on the road and listens for its death or its arrival at the cheese.
func _add_mouse(mouse: Mouse) -> void:
	spawn_count += 1
	mouse.map_ref = self
	el_path.add_child(mouse)
# warning-ignore:return_value_discarded
	mouse.connect("killed", Callable(self, "_on_mouse_killed").bind(mouse))
# warning-ignore:return_value_discarded
	mouse.connect("cheese", Callable(self, "_on_mouse_reached_cheese").bind(mouse))

## Lets up to `count` young of `parent` loose around it, no further than `trail` pixels behind.
## `ini_waves` already counted them.
func release_young(parent: Mouse, count: int, trail: float = YOUNG_TRAIL) -> void:
	var released: int = parent.take_young(count)
	if released > 0:
		Sfx.play_in_crowd($AudioYoung, &"young")
	for i: int in range(released):
		var pup: Mouse = mouse_scene.instantiate() as Mouse
		pup.max_health = Mouse.YOUNG_HEALTH
		pup.speed = parent.speed * parent.young_speed_mult
		pup.update_worth(Mouse.YOUNG_HEALTH)
		_add_mouse(pup)
		pup.place_at(parent.t - randf_range(0.0, trail))
		# fan out sideways from their parent's back
		var side: Tween = pup.create_tween()
		side.tween_property(pup, "v_offset", pup.v_offset, 0.25).from(parent.v_offset).set_ease(Tween.EASE_OUT)

func _on_SpawnTimer_timeout() -> void:
	spawn_new_mouse()
	if $SpawnTimer.wait_time >= 3.0:
		$SpawnTimer.wait_time -= 0.2#$SpawnTimer.wait_time * 0.05
	elif $SpawnTimer.wait_time >= 2.0:
		$SpawnTimer.wait_time -= $SpawnTimer.wait_time * 0.01
	elif $SpawnTimer.wait_time >= 1.2:
		$SpawnTimer.wait_time -= $SpawnTimer.wait_time * 0.005
	elif $SpawnTimer.wait_time >= 0.5:
		$SpawnTimer.wait_time -= $SpawnTimer.wait_time * 0.002
	if $SpawnTimer.wait_time >= 0.5 and Global.DEBUG_MAP_TIMER:
		print("new spawn timer is %f" % $SpawnTimer.wait_time)
	
	
func _on_mouse_killed(mouse: Mouse) -> void:
	var worth: float = mouse.worth
	kill_count += 1
	if mouse is MouseKing:
		$AudioKingFall.play()
	if mouse.is_grabbed():
		# swallowed whole, with any young still on its back
		kill_count += mouse.young_count
		worth += mouse.get_young_worth()
	else:
		release_young(mouse, mouse.young_count)
	kill_worth += worth
	add_coins(worth)
	_pay_lucky_bonus(worth, mouse.global_position)
	update_UI_mousebar()

## Pays the extra coins for a mouse that died at `point`. Only the Lucky Cat with the best bonus earns them,
## and they stay out of `kill_worth`, which decides when the level is won.
func _pay_lucky_bonus(worth: float, point: Vector2) -> void:
	var best: Cat10 = null
	var best_bonus: float = 0.0
	for cat: Cat in get_cats():
		var lucky: Cat10 = cat as Cat10
		if lucky != null and lucky.get_coin_bonus(point) > best_bonus:
			best = lucky
			best_bonus = lucky.get_coin_bonus(point)
	if best != null:
		best.earn(worth * best_bonus)

func _on_mouse_reached_cheese(mouse: Mouse) -> void:
#	kill_count += 1
	stolen_count += 1 + mouse.young_count
	stolen_by[mouse.get_kind()] = stolen_by.get(mouse.get_kind(), 0.0) + mouse.worth + mouse.get_young_worth()
	Sfx.play_in_crowd($AudioStolen, &"stolen")
	add_life(-(mouse.worth + mouse.get_young_worth()))
	update_UI_mousebar()

# connected to cat clicked event by the build cat
func _on_cat_clicked(cat: Cat) -> void:
	print('clicked cat %s' % cat.name)
	if cat == cat_selected:
		unselect_cat(cat)
	else:
		if is_instance_valid(cat_selected):
			cat_selected.deselect()
		select_cat(cat)
		
func unselect_cat(cat: Cat) -> void:
	print('unselecting cat')
	cat_selected = null
	cat.deselect()
	hide_tooltip_on(cat)

func select_cat(cat: Cat) -> void:
	cat.select()
	cat_selected = cat
	show_tooltip_on(cat, 0)

func _on_cat_shoot(bullet: Bullet) -> void:
	# warning-ignore:return_value_discarded
	bullet.connect("hit", Callable(self, "_on_bullet_hit"))

func _on_bullet_hit(bullet: Bullet) -> void:
	shake_for_hit(bullet.damage, bullet.aoe)

## Shakes the camera in step with the strength of a hit. `wide` is for hits that reach an area.
func shake_for_hit(damage: float, wide: bool = false) -> void:
	var amp: float = 0.1 + damage / 30.0
	if wide:
		amp *= 3
	amp = clamp(amp, 0.1, 5)
	var duration: float = 0.08 + 0.03 * amp / 5.0
	$Camera3D.shake(amp, duration)

func _on_SettingsButton_pressed() -> void:
	toggle_pause()

func _on_EllapsedTimer_timeout() -> void:
#	if Global.DEBUG_WIN:
#		Engine.time_scale = 4
#	elif Engine.time_scale > 1:
#		Engine.time_scale = 1
	if kill_count + stolen_count >= spawn_max:
		$EllapsedTimer.stop()
		return
	ellapsed += 1
	update_UI_time()



func _on_ButtonSpeed1_pressed() -> void:
	if state != State.READY: return
	print('pressed speed 1')
	var button: Button = $"%ButtonSpeed1"
	var text: String = button.text
	if text == '1':
		Engine.time_scale = 2
		button.text = '2'
		button.icon = preload("res://assets/play2.png")
	elif text == '2':
		Engine.time_scale = 4
		button.text = '4'
		button.icon = preload("res://assets/play4.png")
	elif text == '4':
		Engine.time_scale = 1
		button.text = '1'
		button.icon = preload("res://assets/play.png")
	
func _on_ButtonSpeed2_pressed() -> void:
	if state != State.READY: return
	print('speed 2 pressed')
	Engine.time_scale = 2

func _on_ButtonSpeed4_pressed() -> void:
	if state != State.READY: return
	print('speed 4 pressed')
	Engine.time_scale = 4
