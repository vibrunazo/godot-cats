extends Button

class_name MapStop

## A stop on the level map: a medallion with the level's number and stars, or a padlock. Its node name is the level's
## scene name. The button also covers the place behind the medallion, so tapping the building works too.

## Color of a cat that has not joined yet.
const SHADOW: Color = Color(0.07, 0.06, 0.12)
const PLATE_OPEN: Texture2D = preload("res://assets/map/stop.png")
const PLATE_LOCKED: Texture2D = preload("res://assets/map/stop_locked.png")
const CAT_SIZE: float = 66.0
## Distance of the first cat from the medallion, and of the others from the one before.
const CAT_GAP: float = 60.0
const CAT_STEP: float = 44.0
## Size of the medallion and of its glow while the van waits here.
const LIT_SIZE: float = 1.2
const LIT_GLOW: float = 1.35

## Cats that join on this level, by `GameData.cat_data` key.
@export var cats: Array[String] = []
## Puts the cats on the left of the medallion. The van waits on the other side.
@export var cats_left: bool = false

## Whether the van waits here, so the level can start. The medallion is larger then and shines brighter.
var lit: bool = false
var glow_tween: Tween = null
var move_tween: Tween = null
var size_tween: Tween = null

@onready var el_medal: Control = $Medal
@onready var el_glow: TextureRect = $Medal/Glow
@onready var el_plate: TextureRect = $Medal/Plate
@onready var el_number: Label = $Medal/Number
@onready var el_lock: TextureRect = $Medal/Lock
@onready var el_stars: StarRow = $Medal/StarRow
@onready var el_cats: Control = $Medal/Cats


func _ready() -> void:
	for key: String in cats:
		el_cats.add_child(_make_cat(key, el_cats.get_child_count()))
	focus_entered.connect(_glow.bind(true))
	focus_exited.connect(_glow.bind(false))
	el_glow.modulate.a = 0.0


func _make_cat(key: String, number: int) -> TextureRect:
	var cat: TextureRect = TextureRect.new()
	cat.name = key
	cat.texture = load("res://assets/cat%02d.png" % key.trim_prefix("Cat").to_int()) as Texture2D
	cat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cat.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cat.size = Vector2.ONE * CAT_SIZE
	cat.pivot_offset = cat.size / 2.0
	var side: float = -1.0 if cats_left else 1.0
	cat.position = Vector2(side * (CAT_GAP + CAT_STEP * number), -8.0) - cat.size / 2.0
	cat.flip_h = cats_left
	return cat


## The level this stop starts.
func get_level() -> String:
	return String(name)


## Middle of the medallion on the map.
func get_point() -> Vector2:
	return position + el_medal.position


## Shows the player's progress on this level. `closed` keeps the padlock on, for a level that is about to open.
func refresh(closed: bool = false) -> void:
	var open: bool = Progress.is_unlocked(get_level())
	var number: int = GameData.LEVELS.find(get_level()) + 1
	accessibility_name = tr("levelmenu_level").format([number])
	el_number.text = str(number)
	# The arrow keys skip a locked level.
	focus_mode = Control.FOCUS_ALL if open else Control.FOCUS_NONE
	el_stars.show_stars(Progress.get_stars(get_level()))
	_show_open(open and not closed)


func _show_open(open: bool) -> void:
	el_plate.texture = PLATE_OPEN if open else PLATE_LOCKED
	el_number.visible = open
	el_stars.visible = open
	el_lock.visible = not open
	for cat: CanvasItem in el_cats.get_children():
		cat.modulate = Color.WHITE if open else SHADOW


## Takes the padlock off and lets the new cat step out of the dark.
func open_up() -> void:
	refresh()
	var tween: Tween = _restart_move().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(el_plate, "scale", Vector2.ONE, 0.45).from(Vector2.ONE * 1.45)
	tween.tween_property(el_number, "scale", Vector2.ONE, 0.45).from(Vector2.ZERO)
	for cat: CanvasItem in el_cats.get_children():
		tween.tween_property(cat, "scale", Vector2.ONE, 0.5).from(Vector2.ONE * 0.4).set_delay(0.15)
		tween.tween_property(cat, "modulate", Color.WHITE, 0.3).from(SHADOW).set_delay(0.15).set_trans(Tween.TRANS_LINEAR)


## Rattles the padlock, for a tap on a level that is still locked.
func rattle() -> void:
	var tween: Tween = _restart_move()
	for angle: float in [0.3, -0.25, 0.18, -0.1, 0.0]:
		tween.tween_property(el_lock, "rotation", angle, 0.06)


## Ends the movement that is still running, so two of them cannot leave the medallion bent.
func _restart_move() -> Tween:
	if move_tween != null:
		move_tween.custom_step(10.0)
		move_tween.kill()
	move_tween = create_tween()
	return move_tween


## Shows that the level can start here, or ends that.
func light_up(on: bool) -> void:
	if lit == on:
		return
	lit = on
	_glow(on or has_focus())
	if size_tween != null:
		size_tween.kill()
	size_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	if on:
		size_tween.set_trans(Tween.TRANS_BACK)
		size_tween.tween_property(el_medal, "scale", Vector2.ONE * LIT_SIZE, 0.4)
		# The light flares up and settles.
		size_tween.tween_property(el_glow, "scale", Vector2.ONE * LIT_GLOW, 0.6).from(Vector2.ONE * 2.2).set_trans(Tween.TRANS_CUBIC)
	else:
		size_tween.tween_property(el_medal, "scale", Vector2.ONE, 0.2)
		size_tween.tween_property(el_glow, "scale", Vector2.ONE, 0.2)


## Lets the chosen stop shine, and the one where the van waits even more.
func _glow(on: bool) -> void:
	if glow_tween != null:
		glow_tween.kill()
	glow_tween = create_tween()
	if on or lit:
		glow_tween.set_loops().set_trans(Tween.TRANS_SINE)
		glow_tween.tween_property(el_glow, "modulate:a", 1.0, 0.25 if lit else 0.7)
		glow_tween.tween_property(el_glow, "modulate:a", 0.7 if lit else 0.45, 0.9 if lit else 0.7)
	else:
		glow_tween.tween_property(el_glow, "modulate:a", 0.0, 0.2)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		accessibility_name = tr("levelmenu_level").format([GameData.LEVELS.find(get_level()) + 1])
