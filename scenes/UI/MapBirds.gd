class_name MapBirds
extends Node2D

## Gulls that fly over the level map every now and then, a few together. Their shadows run over the ground below them.
## The pictures come from tools/map_art/bird.py: a row for each direction, a column for each moment of a wing beat.

## How many directions the pictures have, and how many moments of a wing beat. The column after those is for gliding.
const HEADINGS: int = 24
const BEATS: int = 10
## The moment of the beat that looks most like gliding, where the wings can stop and start.
const LEVEL_WINGS: int = 3
## How far the camera of the map stands above the horizon, in radians, as in bird.py.
const ELEVATION: float = deg_to_rad(35.0)
## Where a shadow falls on the picture for each pixel of height, seen from the bird.
const SHADOW: Vector2 = Vector2(0.68, 1.1)
## The painting is this large. Flocks come from beyond its edge and leave the same way.
const MAP_SIZE: Vector2 = Vector2(1935.0, 1290.0)
const BEYOND: float = 130.0
## The part of the painting that every screen shows. Flocks cross it.
const SEEN: Rect2 = Rect2(200.0, 330.0, 1500.0, 560.0)

## Seconds until the first flock comes, and between two flocks, at least and at most.
@export var first_pause: Vector2 = Vector2(2.0, 5.0)
@export var pause: Vector2 = Vector2(9.0, 22.0)
## Birds in a flock, at least and at most.
@export var birds: Vector2i = Vector2i(2, 5)
## Pixels per second.
@export var speed: float = 66.0
## Width of a bird's picture on the map, in pixels. The wings take up most of it.
@export var bird_width: float = 66.0
## Wing beats per second, at least and at most.
@export var pace: Vector2 = Vector2(1.3, 1.6)
## Seconds a bird beats its wings, and seconds it glides after that, at least and at most.
@export var beating: Vector2 = Vector2(0.9, 1.9)
@export var resting: Vector2 = Vector2(3.5, 7.5)
@export var picture: Texture2D
@export var shadow_picture: Texture2D
## Where the shadows are drawn, so that they lie on the ground, below the levels and the van.
@export var ground: Node2D

## One bird of the flock.
class Bird:
	var body: Sprite2D
	var shade: Sprite2D
	## Its place in the flock: how far behind the first bird, how far to the side and how high, in pixels.
	var behind: float
	var aside: float
	var height: float
	## How fast it beats its wings, in beats per second, and where in a beat it is, from 0 to 1.
	var pace: float
	var beat: float
	## Seconds until it changes between beating and gliding.
	var change: float
	var gliding: bool = false
	## Makes its small detours differ from those of the others.
	var mood: float

var flock: Array[Bird] = []
var way: Curve2D = null
## How far the first bird has come, in pixels.
var flown: float = 0.0
var wait: float = 0.0


func _ready() -> void:
	wait = randf_range(first_pause.x, first_pause.y)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if flock.is_empty():
		wait -= delta
		if wait <= 0.0:
			launch()
		return
	flown += speed * delta
	for bird: Bird in flock:
		_beat(bird, delta)
		_place(bird)
	if flown > way.get_baked_length() + flock[-1].behind:
		clear()


## Sends a new flock across the map, from either side.
func launch() -> void:
	clear()
	way = _find_way()
	for i: int in range(randi_range(birds.x, birds.y)):
		var bird: Bird = Bird.new()
		# A loose wedge.
		var row: int = ceili(i / 2.0)
		bird.behind = row * 52.0 + randf_range(-10.0, 14.0) * signi(i)
		bird.aside = row * 45.0 * (1.0 if i % 2 == 1 else -1.0) + randf_range(-9.0, 9.0)
		bird.height = randf_range(80.0, 100.0)
		bird.pace = randf_range(pace.x, pace.y)
		bird.beat = randf()
		bird.gliding = randf() < 0.7
		bird.change = randf_range(0.0, resting.y if bird.gliding else beating.y)
		bird.mood = randf_range(0.0, TAU)
		bird.shade = _add_sprite(ground, shadow_picture)
		bird.body = _add_sprite(self, picture)
		flock.append(bird)
	flock.sort_custom(func(one: Bird, other: Bird) -> bool: return one.behind < other.behind)
	flown = 0.0
	for bird: Bird in flock:
		_place(bird)


## Takes the flock away and waits for the next one.
func clear() -> void:
	for bird: Bird in flock:
		bird.body.queue_free()
		bird.shade.queue_free()
	flock.clear()
	wait = randf_range(pause.x, pause.y)


## A long bend from one side of the map to the other, through two places that every screen shows.
func _find_way() -> Curve2D:
	var points: Array[Vector2] = [
		Vector2(-BEYOND, randf_range(100.0, 1000.0)),
		SEEN.position + SEEN.size * Vector2(randf_range(0.15, 0.35), randf()),
		SEEN.position + SEEN.size * Vector2(randf_range(0.65, 0.85), randf()),
		Vector2(MAP_SIZE.x + BEYOND, randf_range(100.0, 1000.0))]
	if randf() < 0.5:
		points.reverse()
	var curve: Curve2D = Curve2D.new()
	for i: int in range(points.size()):
		var slope: Vector2 = (points[mini(i + 1, 3)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -slope, slope)
	return curve


func _add_sprite(parent: Node2D, texture: Texture2D) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = texture
	sprite.hframes = BEATS + 1
	sprite.vframes = HEADINGS
	sprite.scale = Vector2.ONE * bird_width * sprite.hframes / texture.get_width()
	parent.add_child(sprite)
	return sprite


## Beats the wings a few times, then glides for a good while.
func _beat(bird: Bird, delta: float) -> void:
	bird.change -= delta
	if bird.gliding:
		if bird.change <= 0.0:
			bird.gliding = false
			bird.beat = float(LEVEL_WINGS) / BEATS
			bird.change = randf_range(beating.x, beating.y)
		return
	bird.beat = fposmod(bird.beat + bird.pace * delta, 1.0)
	if bird.change <= 0.0 and int(bird.beat * BEATS) == LEVEL_WINGS:
		bird.gliding = true
		bird.change = randf_range(resting.x, resting.y)


func _place(bird: Bird) -> void:
	var here: Vector2 = _get_place(bird, flown)
	var ahead: Vector2 = _get_place(bird, flown + 6.0) - here
	# The map is seen at a slant, so ways up and down the screen are longer than they look.
	var heading: float = atan2(-ahead.y / sin(ELEVATION), ahead.x)
	var row: int = posmod(roundi(heading / TAU * HEADINGS), HEADINGS)
	var shown: float = row * TAU / HEADINGS
	# The pictures are 15 degrees apart. Turning them a little covers what is between.
	var turn: float = wrapf(ahead.angle() - Vector2(cos(shown), -sin(shown) * sin(ELEVATION)).angle(), -PI, PI)
	var frame: int = row * (BEATS + 1) + (BEATS if bird.gliding else int(bird.beat * BEATS))
	bird.body.frame = frame
	bird.shade.frame = frame
	bird.body.position = here
	bird.shade.position = here + SHADOW * bird.height
	bird.body.rotation = turn
	bird.shade.rotation = turn


## Where a bird is when the first one has come this far. Before and after its way it flies straight on.
func _get_place(bird: Bird, distance: float) -> Vector2:
	var along: float = distance - bird.behind
	var on_way: float = clampf(along, 4.0, way.get_baked_length() - 4.0)
	var course: Vector2 = (way.sample_baked(on_way + 4.0, true) - way.sample_baked(on_way - 4.0, true)).normalized()
	var place: Vector2 = way.sample_baked(on_way, true) + course * (along - on_way)
	return place + course.orthogonal() * (bird.aside + 9.0 * sin(along * 0.011 + bird.mood))
