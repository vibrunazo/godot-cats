extends SceneTree

## Plays a level without a window, faster than real time, buying a fixed list of cats and upgrades
## as soon as the coins allow. A rough balance check, not a stand-in for playing. Example:
##   godot --headless --fixed-fps 60 --audio-driver Dummy --path . -s res://tools/capture/simulate_level.gd -- map=Map07 build=Cat1@5,2;Cat2@5,3;up2@5,2
## `up1` and `up2` buy the next step of that cat's first or second upgrade.
## `coins=9999 life=9999` lets a build stand from the start and never lose. With a single cat, the health and
## scales it takes off then compare how strong cats are for their price, without the luck of a whole level.

const LIMIT: float = 480.0

var _thieves: PackedStringArray = []
var _health_taken: float = 0.0
var _scales_taken: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0)] = arg.substr(arg.find("=") + 1)
	var map: Node2D = (load("res://scenes/maps/%s.tscn" % args["map"]) as PackedScene).instantiate() as Node2D
	if args.has("coins"):
		map.coins = float(args["coins"])
	if args.has("life"):
		map.life = float(args["life"])
	root.add_child(map)
	current_scene = map
	map.el_path.child_entered_tree.connect(_watch)
	var orders: PackedStringArray = str(args.get("build", "")).split(";", false)
	var bought: int = 0
	var seconds: float = 0.0
	var frightened: float = 0.0
	while map.state == 0 and seconds < LIMIT:
		await physics_frame
		seconds += 1.0 / Engine.physics_ticks_per_second
		for cat: Node2D in map.get_cats():
			if cat.is_scared():
				frightened += 1.0 / Engine.physics_ticks_per_second
		if bought < orders.size() and _buy(map, orders[bought]):
			bought += 1
	print("SIM %s %s life %d/%d, %d of %d mice stolen, bought %d/%d, %d coins left, cats frightened for %ds, %ds" % [
		args["map"], "WON" if map.life > 0.0 and map.state == 1 else ("LOST" if map.state == 1 else "NEVER ENDED"),
		map.life, map.max_life, map.stolen_count, map.spawn_max, bought, orders.size(), map.coins, frightened, seconds])
	print("    took %d health and %d scales off the mice" % [_health_taken, _scales_taken])
	print("    stolen by: ", ", ".join(_thieves) if !_thieves.is_empty() else "nobody")
	paused = false
	quit(0)


## Remembers what each mouse that reaches the cheese was, to show which wave a build cannot handle.
func _watch(node: Node) -> void:
	if !node.is_in_group("mice"):
		return
	var kind: String = node.scene_file_path.get_file().get_basename()
	node.connect("cheese", func() -> void:
		_thieves.append("%s %d hp %d scales" % [kind, node.max_health, node.get_armor_scales()])
		_count(node, node.max_health - node.health))
	node.connect("killed", func() -> void: _count(node, node.max_health))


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
