extends HBoxContainer

class_name StarRow

## Shows the stars of a level next to the empty places of those still to earn.

## A star was put into its place while they were counted up.
signal star_put(place: TextureRect)

## Pause between two stars when they are counted up, in seconds.
const COUNT_PAUSE: float = 0.35

@export var star: Texture2D = preload("res://assets/star.png")
@export var empty: Texture2D = preload("res://assets/star_empty.png")
## Width and height of a star.
@export var star_size: float = 36.0

@onready var el_audio: AudioStreamPlayer = $AudioStar


func _ready() -> void:
	for place: TextureRect in _places():
		place.custom_minimum_size = Vector2.ONE * star_size


func _places() -> Array[TextureRect]:
	return [$Star1, $Star2, $Star3]


## Shows `count` stars at once.
func show_stars(count: int) -> void:
	var places: Array[TextureRect] = _places()
	for i: int in places.size():
		places[i].texture = star if i < count else empty


## Puts the stars in one after another, each with a higher note.
func count_up(count: int) -> void:
	show_stars(0)
	var places: Array[TextureRect] = _places()
	var tween: Tween = create_tween()
	for i: int in mini(count, places.size()):
		tween.tween_interval(COUNT_PAUSE)
		tween.tween_callback(_put_in.bind(places[i], i))


func _put_in(place: TextureRect, number: int) -> void:
	place.texture = star
	star_put.emit(place)
	el_audio.pitch_scale = 1.0 + 0.19 * number
	el_audio.play()
	var tween: Tween = create_tween()
	tween.tween_property(place, "scale", Vector2.ONE, 0.3).from(Vector2.ONE * 1.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
