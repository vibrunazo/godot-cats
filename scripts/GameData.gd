extends Node

## Static definitions of levels, cats and mice, with their preloaded scenes.
## Plain member vars (not @onready) so autoload data is available to maps.

## Scene names of the levels in the order they are played and unlocked.
const LEVELS: Array[String] = [
	"Map01", "Map02", "Map03", "Map04", "Map05", "Map06", "Map07", "Map08", "Map09", "Map10"
]

## Cats that join the agency on each level, by `cat_data` key. The others are there from the levels before.
const NEW_CATS: Dictionary[String, Array] = {
	"Map01": ["Cat1", "Cat2"], "Map02": ["Cat3"], "Map03": ["Cat7"], "Map04": ["Cat9"], "Map05": ["Cat5"],
	"Map06": ["Cat4"], "Map07": ["Cat8"], "Map08": ["Cat6"], "Map09": ["Cat10"], "Map10": []
}
## The cat that handles each kind of mouse best, by `Mouse.get_kind`. The report after a lost level gives this as a tip.
const MOUSE_ANSWERS: Dictionary[String, String] = {
	"regular": "Cat1", "tiny": "Cat2", "big": "Cat3", "armor": "Cat7", "kangaroo": "Cat5", "burrow": "Cat4",
	"mother": "Cat3", "prankster": "Cat8", "king": "Cat7"
}

var cat_data: Dictionary = {
	"Cat1": {
		'id': 0,
		'full_name': 'cat1',
		'description': 'cat1_description',
		'cost': 10
	},
	"Cat2": {
		'id': 1,
		'full_name': 'cat2',
		'description': 'cat2_description',
		'cost': 15
	},
	"Cat3": {
		'id': 2,
		'full_name': 'cat3',
		'description': 'cat3_description',
		'cost': 20
	},
	"Cat4": {
		'id': 3,
		'full_name': 'cat4',
		'description': 'cat4_description',
		'cost': 16
	},
	"Cat5": {
		'id': 4,
		'full_name': 'cat5',
		'description': 'cat5_description',
		'cost': 14
	},
	"Cat6": {
		'id': 5,
		'full_name': 'cat6',
		'description': 'cat6_description',
		'cost': 22
	},
	"Cat7": {
		'id': 6,
		'full_name': 'cat7',
		'description': 'cat7_description',
		'cost': 18
	},
	"Cat8": {
		'id': 7,
		'full_name': 'cat8',
		'description': 'cat8_description',
		'cost': 20
	},
	"Cat9": {
		'id': 8,
		'full_name': 'cat9',
		'description': 'cat9_description',
		'cost': 16
	},
	"Cat10": {
		'id': 9,
		'full_name': 'cat10',
		'description': 'cat10_description',
		'cost': 25
	}
}
var cat_scenes: Array[PackedScene] = [
	preload("res://scenes/cats/Cat01.tscn"),
	preload("res://scenes/cats/Cat02.tscn"),
	preload("res://scenes/cats/Cat03.tscn"),
	preload("res://scenes/cats/Cat04.tscn"),
	preload("res://scenes/cats/Cat05.tscn"),
	preload("res://scenes/cats/Cat06.tscn"),
	preload("res://scenes/cats/Cat07.tscn"),
	preload("res://scenes/cats/Cat08.tscn"),
	preload("res://scenes/cats/Cat09.tscn"),
	preload("res://scenes/cats/Cat10.tscn")
	]
var mouse_scenes: Dictionary = {
	"regular": preload("res://scenes/Mouse.tscn"),
	"burrow": preload("res://scenes/MouseBurrow.tscn"),
	"kangaroo": preload("res://scenes/MouseKangaroo.tscn"),
	"mother": preload("res://scenes/MouseMother.tscn"),
	"prankster": preload("res://scenes/MousePrankster.tscn"),
	"king": preload("res://scenes/MouseKing.tscn")
}
## How many young each mouse type carries, unless a wave sets its own `young` value.
var mouse_young: Dictionary = {
	"mother": 5,
	"king": 24
}


# Declare member variables here. Examples:
# var a = 2
# var b = "text"


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	print('gamedata ready')
	pass # Replace with function body.

func get_cat_data(cat_key: String) -> Dictionary:
	return cat_data[cat_key]

func get_cat_scene(cat_key: String) -> PackedScene:
	return cat_scenes[cat_data[cat_key]['id']]


## Returns the mouse PackedScene corresponding to `mouse_type`, defaulting to `"regular"`.
func get_mouse_scene(mouse_type: String = "regular") -> PackedScene:
	if mouse_scenes.has(mouse_type):
		return mouse_scenes[mouse_type] as PackedScene
	return mouse_scenes["regular"] as PackedScene


## Returns how many young a mouse of `mouse_type` carries by default.
func get_mouse_young(mouse_type: String) -> int:
	return int(mouse_young.get(mouse_type, 0))
	


## Returns the cat that joins on the level after `level`, or an empty text when none does.
func get_next_cat(level: String) -> String:
	var next: int = LEVELS.find(level) + 1
	if next <= 0 or next >= LEVELS.size() or NEW_CATS[LEVELS[next]].is_empty():
		return ""
	return NEW_CATS[LEVELS[next]][0]


# Called every frame. 'delta' is the elapsed time since the previous frame.
#func _process(delta):
#	pass
