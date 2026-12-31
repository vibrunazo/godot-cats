extends Control

class_name TitlePainting

## The battle painting behind the title, split into layers that move: the fighters breathe and threaten each other,
## clouds roll, rain falls, embers rise and lightning strikes. The layers come from `tools/title_art/build_layers.py`.

## Lightning struck, with its strength from 0 to 1.
signal struck(power: float)

## Size of the painting that every layer's position refers to.
const PAINTING_SIZE: Vector2 = Vector2(2688.0, 1792.0)
## How long a bolt takes to light up, so it starts that much before the hit it belongs to. In seconds.
const FLASH_LEAD: float = 0.04
## A hit further back than this is skipped, as after a stutter of the game. In seconds.
const LATEST: float = 0.12
## Hits this close after a strike belong to it, such as the opening hit of the song, which the first strike starts.
const SAME_STRIKE: float = 0.25

## Light on the whole painting at the peak of a strike.
@export var flash_color: Color = Color(1.32, 1.3, 1.5)
## Light on the painting before the first strike reveals it.
@export var dark_color: Color = Color(0.1, 0.09, 0.17)
## The song that lightning keeps time with. Without one, only the first strike falls.
@export var song: AudioStreamPlayer
## The big hits of the song, in order: x is the second it falls on, y how strong its lightning is, from 0 to 1. Those from
## 0.8 on strike in the middle, weaker ones far to the right. `tools/music/find_hits.py` lists the hits of a song.
@export var song_hits: PackedVector2Array = PackedVector2Array()
## Shortest and longest pause between two threats, in seconds.
@export var threat_pause: Vector2 = Vector2(1.8, 3.8)
## How far a fighter lunges, as a share of the full lunge in its material.
@export_range(0.0, 1.0) var threat_strength: float = 0.35

## Stops lightning and threats, for when a menu lies over the painting.
var calm: bool = false:
	set(value):
		calm = value
		if not is_node_ready():
			return
		if calm:
			el_threat_timer.stop()
		else:
			_wait(el_threat_timer, threat_pause)

var last_fighter: Sprite2D = null
var light_tween: Tween = null
var bolt_tween: Tween = null
## The moment of the song up to which hits have struck. INF before it plays.
var heard: float = INF
## How long the sound takes from the game to the speaker, in seconds.
var sound_delay: float = 0.0
## Where the song goes on after its end, and how long it plays from there to its end again. In seconds.
var loop_start: float = 0.0
var loop_length: float = 0.0
## Seconds since the last strike.
var rest: float = 0.0

@onready var el_stage: Node2D = $Stage
@onready var el_bolt_main: Sprite2D = $Stage/BoltMain
@onready var el_bolt_right: Sprite2D = $Stage/BoltRight
@onready var el_magic: Sprite2D = $Stage/Magic
@onready var el_wizard: Sprite2D = $Stage/Wizard
@onready var el_threat_timer: Timer = $ThreatTimer
@onready var cats: Array[Sprite2D] = [$Stage/Wizard, $Stage/Frisky, $Stage/Ninja]
@onready var mice: Array[Sprite2D] = [$Stage/King, $Stage/WhiteMouse, $Stage/Jester]


func _ready() -> void:
	el_bolt_main.hide()
	el_bolt_right.hide()
	resized.connect(_fit)
	_fit()
	_reveal()


## Scales the painting so it covers the whole screen, whatever its shape.
func _fit() -> void:
	var cover: float = maxf(size.x / PAINTING_SIZE.x, size.y / PAINTING_SIZE.y)
	el_stage.scale = Vector2.ONE * cover
	el_stage.position = (size - PAINTING_SIZE * cover) / 2.0


## Opens on a dark battlefield, which the first lightning lights up.
func _reveal() -> void:
	el_stage.modulate = dark_color
	await get_tree().create_timer(0.35).timeout
	strike(el_bolt_main, 1.0)
	threaten(cats.pick_random())
	threaten(mice.pick_random())
	calm = calm


func _wait(timer: Timer, pause: Vector2) -> void:
	timer.start(randf_range(pause.x, pause.y))


## Strikes when the player hears a big hit of the song.
func _process(delta: float) -> void:
	rest += delta
	if calm or song == null or not song.playing:
		heard = INF
		return
	if heard == INF:
		sound_delay = AudioServer.get_output_latency()
		loop_start = song.stream.get("loop_offset")
		loop_length = song.stream.get_length() - loop_start
	var now: float = song.get_playback_position() + AudioServer.get_time_since_last_mix() - sound_delay + FLASH_LEAD
	if now < heard - 1.0:
		# The song went back to where it loops. If that does not explain it, the song has just started.
		heard -= loop_length
		if absf(now - heard) > 0.5:
			heard = now - 0.05
	for hit: Vector2 in song_hits:
		# A hit that is over comes again in the next round, maybe so soon that its bolt has to start before this one ends.
		var moment: float = hit.x + loop_length if hit.x <= heard and hit.x >= loop_start else hit.x
		if moment > heard and moment <= now and now - moment < LATEST and rest > SAME_STRIKE:
			_strike_with(hit.y)
	heard = maxf(heard, now)


func _strike_with(power: float) -> void:
	if power >= 0.8:
		strike(el_bolt_main, power)
	else:
		el_bolt_right.flip_h = randf() < 0.5
		strike(el_bolt_right, power)


## Lets a bolt flicker and lights up the battlefield with it.
func strike(bolt: Sprite2D, power: float) -> void:
	rest = 0.0
	var glow: Color = Color.WHITE * power
	# Two hits can follow each other faster than a bolt fades.
	if bolt_tween:
		bolt_tween.kill()
	el_bolt_main.hide()
	el_bolt_right.hide()
	bolt.modulate = Color.BLACK
	bolt.show()
	bolt_tween = create_tween()
	bolt_tween.tween_property(bolt, "modulate", glow, 0.04)
	bolt_tween.tween_property(bolt, "modulate", glow * 0.35, 0.07)
	bolt_tween.tween_property(bolt, "modulate", glow, 0.05)
	bolt_tween.tween_property(bolt, "modulate", Color.BLACK, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	bolt_tween.tween_callback(bolt.hide)
	if light_tween:
		light_tween.kill()
	light_tween = create_tween()
	light_tween.tween_property(el_stage, "modulate", Color.WHITE.lerp(flash_color, power), 0.06)
	light_tween.tween_property(el_stage, "modulate", Color.WHITE, 0.6)
	struck.emit(power)


## Makes a fighter lean toward the enemy for a moment.
func threaten(fighter: Sprite2D) -> void:
	last_fighter = fighter
	var tween: Tween = create_tween()
	tween.tween_method(_set_lunge.bind(fighter), 0.0, threat_strength, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(0.15)
	tween.tween_method(_set_lunge.bind(fighter), threat_strength, 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## The magic is a layer of its own, so it has to follow the wizard.
func _set_lunge(amount: float, fighter: Sprite2D) -> void:
	(fighter.material as ShaderMaterial).set_shader_parameter("lunge", amount)
	if fighter == el_wizard:
		(el_magic.material as ShaderMaterial).set_shader_parameter("lunge", amount)


## One side answers the other.
func _on_ThreatTimer_timeout() -> void:
	threaten((mice if last_fighter in cats else cats).pick_random())
	_wait(el_threat_timer, threat_pause)
