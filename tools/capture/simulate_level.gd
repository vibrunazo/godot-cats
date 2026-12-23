extends SceneTree

## Plays a level without a window, faster than real time, buying a fixed list of cats and upgrades
## as soon as the coins allow. A rough balance check, not a stand-in for playing. Example:
##   godot --headless --fixed-fps 60 --audio-driver Dummy --path . -s res://tools/capture/simulate_level.gd -- map=Map07 build=Cat1@5,2;Cat2@5,3;up2@5,2
## `up1` and `up2` buy the next step of that cat's first or second upgrade.
## `plan=Cat1,Cat2,up` picks the cells itself instead: it goes round the list, puts each cat where it covers the most
## road (a Diva where she reaches the most cats) and lets `up` buy the cheapest upgrade on offer.
## `tools/capture/balance_levels.py` runs such plans on every level. `seed=1` makes the mice the same every time.
## `health=1.5` gives every mouse but the tiny ones half as much health again, to find how much a level can take.
## `coins=9999 life=9999` lets a build stand from the start and never lose. With a single cat, the health and
## scales it takes off then compare how strong cats are for their price, without the luck of a whole level.

const LIMIT: float = 480.0
## Same as `Mouse.YOUNG_HEALTH`, which scripts run with -s cannot name while they load.
const TINY_HEALTH: float = 8.0
## Pixels between the road points that plans measure cells with.
const ROAD_STEP: float = 16.0

var _thieves: PackedStringArray = []
var _health_taken: float = 0.0
var _scales_taken: int = 0
var _seconds: float = 0.0
var _built: PackedStringArray = []
var _road: PackedVector2Array = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0)] = arg.substr(arg.find("=") + 1)
	if args.has("seed"):
		seed(int(args["seed"]))
	var map: Node2D = (load("res://scenes/maps/%s.tscn" % args["map"]) as PackedScene).instantiate() as Node2D
	if args.has("coins"):
		map.coins = float(args["coins"])
	if args.has("life"):
		map.life = float(args["life"])
	if args.has("health"):
		_scale_health(map, float(args["health"]))
	root.add_child(map)
	current_scene = map
	map.el_path.child_entered_tree.connect(_watch)
	var orders: PackedStringArray = str(args.get("build", "")).split(";", false)
	var plan: PackedStringArray = str(args.get("plan", "")).split(",", false)
	var bought: int = 0
	var frightened: float = 0.0
	while map.state == 0 and _seconds < LIMIT:
		await physics_frame
		_seconds += 1.0 / Engine.physics_ticks_per_second
		for cat: Node2D in map.get_cats():
			if cat.is_scared():
				frightened += 1.0 / Engine.physics_ticks_per_second
		if !plan.is_empty():
			if _follow_plan(map, plan[bought % plan.size()]):
				bought += 1
		elif bought < orders.size() and _buy(map, orders[bought]):
			bought += 1
	print("SIM %s %s life %d/%d, %d of %d mice stolen, bought %d/%d, %d coins left, cats frightened for %ds, %ds" % [
		args["map"], "WON" if map.life > 0.0 and map.state == 1 else ("LOST" if map.state == 1 else "NEVER ENDED"),
		map.life, map.max_life, map.stolen_count, map.spawn_max, bought, orders.size(), map.coins, frightened, _seconds])
	if !plan.is_empty():
		print("    built: ", " ".join(_built))
	print("    took %d health and %d scales off the mice" % [_health_taken, _scales_taken])
	for cat: Node2D in map.get_cats():
		if cat.cat_name == "Cat10":
			print("    a Lucky Cat earned %d coins and cost %d" % [cat.earned, cat.total_cost])
	print("    stolen by: ", ", ".join(_thieves) if !_thieves.is_empty() else "nobody")
	paused = false
	quit(0)


## Multiplies the health a level's waves roll. Tiny mice keep theirs, since swarms count by number.
func _scale_health(map: Node2D, factor: float) -> void:
	var waves: Array = map.wave_list.duplicate(true)
	for wave: Dictionary in waves:
		if float(wave.size_max) > TINY_HEALTH:
			wave.size_min = float(wave.size_min) * factor
			wave.size_max = float(wave.size_max) * factor
	map.wave_list = waves


## Remembers what each mouse that reaches the cheese was, to show which wave a build cannot handle.
func _watch(node: Node) -> void:
	if !node.is_in_group("mice"):
		return
	var kind: String = node.scene_file_path.get_file().get_basename()
	node.connect("cheese", func() -> void:
		_thieves.append("%s %d hp %d scales at %ds" % [kind, node.max_health, node.get_armor_scales(), _seconds])
		_count(node, node.max_health - node.health))
	node.connect("killed", func() -> void:
		_count(node, node.max_health)
		if kind == "MouseKing":
			print("    the Rat King fell at %ds, %d%% along the road" % [_seconds, node.progress_ratio * 100.0]))


func _count(mouse: Node, health: float) -> void:
	_health_taken += health
	_scales_taken += mouse.get_max_armor_scales() - mouse.get_armor_scales()


## Tries one order such as `Cat1@5,2` or `up2@5,2`; returns true once it is bought.
func _buy(map: Node2D, order: String) -> bool:
	var what: String = order.get_slice("@", 0)
	var xy: PackedStringArray = order.get_slice("@", 1).split(",")
	var cell: Vector2i = Vector2i(int(xy[0]), int(xy[1]))
	if what.begins_with("up"):
		var cat: Node2D = map.cats_dict.get(cell) as Node2D
		var button: TextureButton = cat.buttons[int(what.substr(2))]
		if map.coins < button.action.cost:
			return false
		cat.on_action_confirm(button.action, button)
		return true
	if !map.available_cats.has(what):
		push_error("%s is not offered on this level" % what)
		return true
	if map.coins < map.data[what]["cost"]:
		return false
	map.action_pressed(what, null)
	map.cat_building.global_position = Vector2(cell * 128 + Vector2i(64, 64))
	map.action_released(what, null)
	if map.cats_dict.get(cell) == null:
		push_error("cannot build %s" % order)
	return true


## Tries the next step of a plan: a cat's name, or `up` for the cheapest upgrade. Returns true once it is done or
## cannot be done at all, such as when no cell or upgrade is left.
func _follow_plan(map: Node2D, step: String) -> bool:
	if step == "up":
		var choice: TextureButton = null
		var owner_cat: Node2D = null
		for cat: Node2D in map.get_cats():
			for button: TextureButton in [cat.el_up1_button, cat.el_up2_button]:
				if button.visible and button.action != null and button.action.cost > 0 and (choice == null or button.action.cost < choice.action.cost):
					choice = button
					owner_cat = cat
		if choice == null:
			return true
		if map.coins < choice.action.cost:
			return false
		var paid: float = map.coins
		owner_cat.on_action_confirm(choice.action, choice)
		if map.coins < paid:
			_built.append("%s+" % owner_cat.cat_name)
		return true
	if map.coins < map.data[step]["cost"]:
		return false
	var cell: Vector2i = _best_cell(map, step)
	if cell.x < 0:
		return true
	_built.append("%s@%d,%d" % [step, cell.x, cell.y])
	return _buy(map, "%s@%d,%d" % [step, cell.x, cell.y])


## Returns the free cell where this cat has the most road in range, or (-1, -1) when none is left.
## A Diva and a Lucky Cat go where most cats are, and the others like to sit near a Diva.
func _best_cell(map: Node2D, cat_key: String) -> Vector2i:
	if _road.is_empty():
		var at: float = 0.0
		while at < map.el_path.curve.get_baked_length():
			_road.append(map.get_road_transform(at).origin)
			at += ROAD_STEP
	var sample: Node2D = root.get_node("GameData").get_cat_scene(cat_key).instantiate() as Node2D
	var reach: float = sample.aggro_range
	sample.free()
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: float = 0.0
	for x: int in range(map.max_cell_x + 1):
		for y: int in range(map.max_cell_y + 1):
			var center: Vector2 = Vector2(x, y) * 128.0 + Vector2(64.0, 64.0)
			if !map.can_build(center):
				continue
			var score: float = 0.0
			for point: Vector2 in _road:
				score += 1.0 if point.distance_to(center) <= reach else 0.0
			for cat: Node2D in map.get_cats():
				if ["Cat8", "Cat10"].has(cat_key) and cat.global_position.distance_to(center) <= reach:
					score += 1000.0
				elif cat.cat_name == "Cat8" and cat.global_position.distance_to(center) <= cat.aggro_range:
					score *= 1.25
			if score > best_score:
				best_score = score
				best = Vector2i(x, y)
	return best
