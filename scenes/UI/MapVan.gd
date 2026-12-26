extends Node2D

class_name MapVan

## The agency's van on the level map. It is painted from 24 directions and cut into parts, which one set of
## animations moves in all of them: the AnimationPlayer changes `bounce`, `lean`, `sway`, `perk` and `squash`, and this
## script shows them for the direction the van faces. The pictures come from `tools/map_art/van.py` and `van_sheet.py`.

## Heading of the first picture and the step to the next one, in degrees. 0 drives right, 90 away, 180 left, 270 closer.
const FIRST_HEADING: float = -15.0
const HEADING_STEP: float = 15.0
const HEADINGS: int = 24
## Rows of the pictures that belong together, one for each part. The second half of the headings is below the first.
const PARTS: int = 6
## Size of one picture, and how many of its pixels are a meter of the model.
const CELL: float = 240.0
const TEXELS: float = CELL / 5.2
## Pixels of the map for a meter of the model.
const METER: float = 29.6
## The camera looks down this steeply, in radians.
const ELEVATION: float = 0.6109
## The model's height in the middle of a picture.
const MIDDLE: float = 0.95
## Where the parts are attached, in meters: ahead of the middle of the van, to its left, above the road.
const TAIL: Vector3 = Vector3(-1.7, 0.0, 0.95)
const EAR_LEFT: Vector3 = Vector3(0.22, 0.52, 2.15)
const EAR_RIGHT: Vector3 = Vector3(0.22, -0.52, 2.15)
const AXLE_HEIGHT: float = 0.4
const AXLES: Array[float] = [-0.98, 1.02]
const HUB_SIDE: float = 0.93
const HUB_RADIUS: float = 0.26
## The hubcaps turn slower than the wheels would, since five holes seem to turn backwards at full speed.
const SPIN: float = 0.55
## The van leans at most this far, in radians, where the road climbs a bridge.
const STEEPEST: float = 0.3

## The body rides on springs. A push now and then sets it rocking, and it swings slowly until it has settled.
## How fast it swings, in radians per second, and how fast it settles, in shares per second.
const SPRING: float = 4.6
const SETTLING: float = 1.1
## Seconds between two pushes, the shortest and the longest time, while the van waits and while it drives.
const PUSHES_PARKED: Vector2 = Vector2(0.9, 3.8)
const PUSHES_DRIVING: Vector2 = Vector2(0.25, 0.8)
## How hard a push is, in pixels per second for the whole body and in radians per second for its nose.
const PUSH: Vector2 = Vector2(6.0, 13.0)
const PUSH_NOSE: float = 0.1
## The body stays within these heights, in pixels, so it neither leaves its wheels nor sits on the road.
const LOWEST: float = -3.0
const HIGHEST: float = 3.5

## Pixels the body is lifted off its wheels.
@export var bounce: float = 0.0
## Radians the nose is lifted.
@export var lean: float = 0.0
## Radians the tail is turned.
@export var sway: float = 0.0
## Radians both ears are turned, away from each other.
@export var perk: float = 0.0
## Height of the body, 1 as it is. It gets wider when it gets lower.
@export var squash: float = 1.0

## Direction on the ground in degrees, and the slope of the road on the screen in radians.
var heading: float = 0.0
var slope: float = 0.0
## How far the van has driven, in pixels.
var driven: float = 0.0
## Whether the road shakes the van now.
var driving: bool = false
## What the springs add to `bounce` and `lean`, how fast that changes, and the seconds until the next push.
var ride: float = 0.0
var ride_speed: float = 0.0
var pitch: float = 0.0
var pitch_speed: float = 0.0
var next_push: float = 1.0

@onready var el_shadow: Sprite2D = $Shadow
@onready var el_wheels: Sprite2D = $Wheels
@onready var el_hubs: Array[Sprite2D] = [$HubRear, $HubFront]
@onready var el_body: Node2D = $Body
@onready var el_paint: Sprite2D = $Body/Paint
@onready var el_tail: Sprite2D = $Body/Paint/Tail
@onready var el_ear_left: Sprite2D = $Body/Paint/EarLeft
@onready var el_ear_right: Sprite2D = $Body/Paint/EarRight
@onready var el_dust: CPUParticles2D = $Dust
@onready var el_anim: AnimationPlayer = $Anim


func _ready() -> void:
	park()


func _process(delta: float) -> void:
	_ride(minf(delta, 0.05))
	_pose()


## Moves the body on its springs and gives it a push every now and then.
func _ride(delta: float) -> void:
	next_push -= delta
	if next_push <= 0.0:
		var pause: Vector2 = PUSHES_DRIVING if driving else PUSHES_PARKED
		next_push = randf_range(pause.x, pause.y)
		ride_speed += randf_range(PUSH.x, PUSH.y) * (1.0 if randf() < 0.5 else -1.0)
		pitch_speed += randf_range(-PUSH_NOSE, PUSH_NOSE)
	ride_speed -= (SPRING * SPRING * ride + 2.0 * SETTLING * ride_speed) * delta
	ride += ride_speed * delta
	if ride < LOWEST or ride > HIGHEST:
		ride = clampf(ride, LOWEST, HIGHEST)
		ride_speed = 0.0
	pitch_speed -= (SPRING * SPRING * pitch + 2.0 * SETTLING * pitch_speed) * delta
	pitch += pitch_speed * delta


## Turns the van. `tilt` is how much steeper the road is on the screen than a flat road that way, in radians.
func face(degrees: float, tilt: float = 0.0) -> void:
	heading = degrees
	slope = clampf(tilt, -STEEPEST, STEEPEST)


## Starts driving.
func depart() -> void:
	el_anim.play("start")
	el_anim.queue("drive")
	el_dust.emitting = true
	driving = true


## Comes to a stop, a moment before the van stands still.
func brake() -> void:
	el_anim.clear_queue()
	el_anim.play("stop")
	el_dust.emitting = false
	driving = false


## Honks and stays.
func arrive() -> void:
	el_dust.emitting = false
	driving = false
	el_anim.clear_queue()
	el_anim.play("honk")
	el_anim.queue("parked")


## Stands still from one moment to the next.
func park() -> void:
	el_dust.emitting = false
	driving = false
	el_anim.clear_queue()
	el_anim.play("parked")


## Where a point of the model is on the screen, in meters from the middle of the van on the road. `angle` is its heading.
func _project(point: Vector3, angle: float) -> Vector2:
	var right: float = point.x * cos(angle) - point.y * sin(angle)
	var away: float = point.x * sin(angle) + point.y * cos(angle)
	return Vector2(right, -(point.z * cos(ELEVATION) + away * sin(ELEVATION)))


## Shows a part so that it turns around `point`, although all pictures share one frame.
func _place(part: Sprite2D, picture: int, point: Vector3, angle: float) -> void:
	var pivot: Vector2 = _project(point, angle) * TEXELS
	part.frame_coords = Vector2i(picture % part.hframes, part.frame_coords.y % PARTS + picture / part.hframes * PARTS)
	part.position = pivot
	part.offset = Vector2(0.0, -MIDDLE * cos(ELEVATION) * TEXELS) - pivot


func _pose() -> void:
	var picture: int = posmod(roundi((heading - FIRST_HEADING) / HEADING_STEP), HEADINGS)
	# The parts are attached where the picture shows them, which is not quite where the exact heading would.
	var angle: float = deg_to_rad(FIRST_HEADING + picture * HEADING_STEP)
	# 1 driving right, -1 driving left, 0 driving away or closer
	var side: float = cos(angle)
	rotation = slope * side * side
	for part: Sprite2D in [el_shadow, el_wheels, el_paint] as Array[Sprite2D]:
		_place(part, picture, Vector3.ZERO, angle)
	_place(el_tail, picture, TAIL, angle)
	_place(el_ear_left, picture, EAR_LEFT, angle)
	_place(el_ear_right, picture, EAR_RIGHT, angle)
	# From the side and from the front the tail is behind the van, from behind it is in front of it.
	el_tail.show_behind_parent = absf(side) > 0.8 or sin(angle) < 0.0
	el_tail.rotation = sway * (side if absf(side) > 0.3 else 1.0)
	el_ear_left.rotation = -perk
	el_ear_right.rotation = perk
	el_body.position = Vector2(0.0, -bounce - ride)
	el_body.rotation = -(lean + pitch) * side
	el_body.scale = Vector2(1.0 + (1.0 - squash) * 0.6, squash)
	for i: int in range(2):
		var near: float = -HUB_SIDE if side >= 0.0 else HUB_SIDE
		var hub: Sprite2D = el_hubs[i]
		# The wheel is a circle that the camera sees from the side and from above.
		var flat: Transform2D = Transform2D(Vector2(cos(angle), -sin(angle) * sin(ELEVATION)), Vector2(0.0, cos(ELEVATION)), _project(Vector3(AXLES[i], near, AXLE_HEIGHT), angle) * METER)
		hub.visible = absf(side) > 0.2
		hub.transform = flat * Transform2D(driven * SPIN / (AXLE_HEIGHT * METER), Vector2.ONE * HUB_RADIUS * METER / 32.0, 0.0, Vector2.ZERO)
	el_dust.position = _project(Vector3(AXLES[0] - 0.4, 0.0, 0.0), angle) * METER
