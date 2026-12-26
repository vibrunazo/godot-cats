class_name JobReport
extends Control

## The screen after a battle: the client's review of the job, on a clipboard. After a win it counts up the stars and
## introduces the cat that joins on the next job. After a loss it shows which mice got through and which cat handles them.
## The art comes from tools/affinity/job_report.js and large_sprites.js, the reviews from the translations.

const CAT_PICTURE: String = "res://assets/report/cat%02d_large.png"
const SIGN_WON: Texture2D = preload("res://assets/report/report_sign_won.png")
const SIGN_LOST: Texture2D = preload("res://assets/report/report_sign_lost.png")
const MEDAL_WON: Texture2D = preload("res://assets/report/report_medal_won.png")
const MEDAL_LOST: Texture2D = preload("res://assets/report/report_medal_lost.png")
const MUSIC_WON: AudioStream = preload("res://assets/audio/OMS - pause start.mp3")
const MUSIC_LOST: AudioStream = preload("res://assets/audio/OMS - opening short.mp3")
const SQUEAK: AudioStream = preload("res://assets/audio/pups_squeak.wav")
const PURR: AudioStream = preload("res://assets/audio/cat-purr.wav")
## How each cat says hello, as in the battles. Those not listed purr.
const HELLOS: Dictionary[String, AudioStream] = {
	"Cat4": preload("res://assets/audio/hello_detective.wav"),
	"Cat5": preload("res://assets/audio/hello_furry.wav"),
	"Cat6": preload("res://assets/audio/hello_sniper.wav"),
	"Cat7": preload("res://assets/audio/hello_ninja.wav"),
	"Cat8": preload("res://assets/audio/hello_diva.wav"),
	"Cat9": preload("res://assets/audio/hello_handy.wav"),
	"Cat10": preload("res://assets/audio/hello_lucky.wav"),
}
## How loud the voices are, in dB, as in the battles.
const HELLO_VOLUME: float = -10.0
const PURR_VOLUME: float = -2.0
const SQUEAK_VOLUME: float = -11.0
## Picture of each kind of mouse, and its size in the medal.
const MICE: Dictionary[String, Array] = {
	"regular": [preload("res://assets/report/mouse01_large.png"), 0.62],
	"tiny": [preload("res://assets/report/mouse01_large.png"), 0.34],
	"big": [preload("res://assets/report/mouse01_large.png"), 0.8],
	"armor": [preload("res://assets/report/mouse01_large.png"), 0.7],
	"burrow": [preload("res://assets/report/mouse02_large.png"), 0.7],
	"kangaroo": [preload("res://assets/report/mouse03_large.png"), 0.72],
	"mother": [preload("res://assets/report/mouse04_large.png"), 0.7],
	"prankster": [preload("res://assets/report/mouse05_large.png"), 0.7],
	"king": [preload("res://assets/report/mouse06_large.png"), 0.8],
}
## Armor scales on the mouse in the medal.
const SCALES: int = 9
## Color of the dark over the battle.
const SHADE_WON: Color = Color(0.1, 0.06, 0.16, 0.74)
const SHADE_LOST: Color = Color(0.05, 0.07, 0.13, 0.82)
const SILHOUETTE: Color = Color(0.06, 0.04, 0.1)
## The team, with a happy and a sad face.
const TEAM: Dictionary[String, Array] = {
	"Frisky": [preload("res://assets/report/cat01_large.png"), preload("res://assets/report/cat01_sad_large.png")],
	"Witch": [preload("res://assets/report/cat02_large.png"), preload("res://assets/report/cat02_sad_large.png")],
}
## Color of the team after a lost job.
const GLOOMY: Color = Color(0.72, 0.76, 0.9)
## How far the clipboard moves to the right when nothing is shown beside it, in pixels.
const ALONE: float = 272.0
## Seconds after which the review is written, when no stars are counted.
const REVIEW_TIME: float = 0.9

## True after a won battle, false after a lost one.
var won: bool = false
var tweens: Array[Tween] = []

@onready var el_shade: ColorRect = $Shade
@onready var el_main: Control = $Stage/Main
@onready var el_board: Control = $Stage/Main/Board
@onready var el_rays: ColorRect = $Stage/Main/Rays
@onready var el_sign: TextureRect = $Stage/Main/Sign
@onready var el_title: Label = $Stage/Main/Sign/Title
@onready var el_stars: StarRow = $Stage/Main/Board/StarRow
@onready var el_review: Label = $Stage/Main/Board/Review
@onready var el_client: Label = $Stage/Main/Board/Client
@onready var el_score: Label = $Stage/Main/Board/Score/Count
@onready var el_goal: Label = $Stage/Main/Board/Score/Goal
@onready var el_cheese: TextureRect = $Stage/Main/Board/Score/Cheese
@onready var el_team: Node2D = $Stage/Main/Team
@onready var el_button: Button = $Stage/Main/MainButton
@onready var el_side_button: Button = $Stage/Main/SideButton
@onready var el_side: Control = $Stage/Side
@onready var el_side_rays: ColorRect = $Stage/Side/Rays
@onready var el_medal: TextureRect = $Stage/Side/Medal
@onready var el_figure: Sprite2D = $Stage/Side/Medal/Figure
@onready var el_loot: Sprite2D = $Stage/Side/Medal/Figure/Loot
@onready var el_note: Control = $Stage/Side/Note
@onready var el_heading: Label = $Stage/Side/Note/Heading
@onready var el_name: Label = $Stage/Side/Note/Name
@onready var el_text: Label = $Stage/Side/Note/Row/Text
@onready var el_helper: TextureRect = $Stage/Side/Note/Row/Helper
@onready var el_sparks: CPUParticles2D = $Stage/Sparks
@onready var el_confetti: CPUParticles2D = $Stage/Confetti
@onready var el_music: AudioStreamPlayer = $AudioMusic
@onready var el_hello: AudioStreamPlayer = $AudioHello


## Opens the report on a won level. `new_cat` is the cat that joins on the next level, if this win opened it.
func show_won(level: String, stars: int, life: float, max_life: float, new_cat: String = "") -> void:
	won = true
	el_title.text = "report_won"
	_write_review(level, stars)
	el_goal.text = "report_all" if life >= max_life else ""
	if stars < Progress.MAX_STARS:
		el_goal.text = tr("report_more").format([ceili(Progress.STAR_SHARES[stars - 1] * max_life)])
	el_button.text = "menu_next"
	el_side_button.text = "report_again"
	el_side.visible = not new_cat.is_empty()
	if el_side.visible:
		_show_new_cat(new_cat)
	await _open()
	el_stars.count_up(stars)
	_count(tr("report_saved").replace("{1}", str(int(max_life))), int(life))
	var written: float = StarRow.COUNT_PAUSE * stars + 0.4
	_write(written)
	if el_side.visible:
		_introduce(written + 0.6)
	if stars == Progress.MAX_STARS:
		var party: Tween = _tween()
		party.tween_interval(StarRow.COUNT_PAUSE * stars)
		party.tween_callback(el_confetti.restart)


## Opens the report on a lost level. `done` is the share of the job that was done, `thief` the kind of mouse that took the
## most cheese (`Mouse.get_kind`) and `cats` the cats on offer on this level.
func show_lost(level: String, done: float, thief: String, cats: Array[String]) -> void:
	won = false
	el_title.text = "report_lost"
	_write_review(level, 0)
	el_goal.text = ""
	el_button.text = "report_retry"
	el_side_button.text = "report_map"
	el_side.visible = MICE.has(thief)
	if el_side.visible:
		_show_thief(thief, cats)
	await _open()
	el_stars.show_stars(0)
	_count(tr("report_done"), clampi(floori(done * 100.0), 0, 99))
	_write(REVIEW_TIME)
	if el_side.visible:
		_introduce(REVIEW_TIME + 0.5)


## Going back leads to the map. The first other key gives a button the focus. Until then none has the frame of a focused one, since most play by touch.
func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		leave()
		return
	if not is_visible_in_tree() or get_viewport().gui_get_focus_owner() != null:
		return
	for action: StringName in [&"ui_accept", &"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_focus_next"]:
		if event.is_action_pressed(action):
			el_button.grab_focus()
			get_viewport().set_input_as_handled()
			return


func _write_review(level: String, stars: int) -> void:
	el_review.text = "\u201c%s\u201d" % tr("review_%s_%d" % [level, stars])
	el_client.text = "\u2014 %s" % tr("client_%s" % level)


func _show_new_cat(cat: String) -> void:
	var number: int = cat.trim_prefix("Cat").to_int()
	el_medal.texture = MEDAL_WON
	el_figure.texture = load(CAT_PICTURE % number) as Texture2D
	el_figure.scale = Vector2.ONE * 0.62
	el_figure.offset = Vector2(-12.0, 10.0)
	el_loot.visible = false
	el_heading.text = "report_joins"
	el_name.text = GameData.cat_data[cat].full_name
	el_text.text = "intro_%s" % cat.to_lower()
	el_helper.visible = false
	el_hello.stream = HELLOS.get(cat, PURR)
	el_hello.volume_db = HELLO_VOLUME if HELLOS.has(cat) else PURR_VOLUME


func _show_thief(thief: String, cats: Array[String]) -> void:
	el_medal.texture = MEDAL_LOST
	el_figure.texture = MICE[thief][0]
	el_figure.scale = Vector2.ONE * (MICE[thief][1] as float)
	el_figure.offset = Vector2(0.0, 0.0)
	el_loot.visible = true
	for part: Node in el_figure.get_children():
		if part != el_loot:
			part.free()
	if thief == "armor":
		_put_on_armor()
	el_heading.text = "report_thief"
	el_name.text = "mouse_%s" % thief
	var tip: String = thief if cats.has(GameData.MOUSE_ANSWERS[thief]) else "regular"
	el_text.text = "tip_%s" % tip
	el_helper.visible = true
	el_helper.texture = load(CAT_PICTURE % GameData.MOUSE_ANSWERS[tip].trim_prefix("Cat").to_int()) as Texture2D
	el_hello.stream = SQUEAK
	el_hello.volume_db = SQUEAK_VOLUME


## Lays rows of scales over the back of the mouse, each overlapping the row behind it, as `MouseArmor` does.
func _put_on_armor() -> void:
	for i: int in range(SCALES):
		var plate: Sprite2D = Sprite2D.new()
		plate.texture = MouseArmor.SCALE_TEX_PRIMARY if i % 2 == 0 else MouseArmor.SCALE_TEX_ALT
		plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var row: int = i / 3
		plate.position = Vector2(-22.0 + 32.0 * row, (i % 3 - 1) * 30.0)
		plate.scale = Vector2.ONE * 0.6
		el_figure.add_child(plate)


## Stops the battle and lets the clipboard drop in. Returns once it is there.
func _open() -> void:
	for tween: Tween in tweens:
		tween.kill()
	tweens.clear()
	Global.fade_out_game_volume()
	await get_tree().create_timer(0.2).timeout
	get_tree().paused = true
	el_sign.texture = SIGN_WON if won else SIGN_LOST
	el_title.add_theme_color_override("font_outline_color", Color(0.13, 0.27, 0.07) if won else Color(0.29, 0.06, 0.05))
	el_shade.color = SHADE_WON if won else SHADE_LOST
	el_rays.visible = won
	el_side_rays.visible = won
	el_cheese.visible = won
	el_main.position.x = 0.0 if el_side.visible else ALONE
	el_stars.show_stars(0)
	el_score.text = ""
	el_goal.modulate.a = 0.0
	el_review.visible_ratio = 0.0
	el_client.modulate.a = 0.0
	el_medal.scale = Vector2.ZERO
	el_note.modulate.a = 0.0
	el_side_rays.modulate.a = 0.0
	el_music.stream = MUSIC_WON if won else MUSIC_LOST
	el_music.volume_db = 10.0 if won else 0.0
	el_music.play()

	# The parts wait outside or tiny until it is their turn, since a delayed tween sets its first value only then.
	el_sign.scale = Vector2.ZERO
	el_button.scale = Vector2.ZERO
	el_side_button.scale = Vector2.ZERO
	el_shade.modulate.a = 0.0
	el_rays.modulate.a = 0.0
	var tween: Tween = _tween().set_parallel()
	tween.tween_property(el_shade, "modulate:a", 1.0, 0.25)
	tween.tween_property(el_rays, "modulate:a", 1.0, 0.6).set_delay(0.4)
	tween.tween_property(el_board, "position:y", el_board.position.y, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(el_board, "rotation", 0.0 if won else -0.012, 0.6).from(-0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(el_sign, "scale", Vector2.ONE, 0.35).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# A lost job leaves the sign hanging a little crooked.
	tween.tween_property(el_sign, "rotation", 0.0 if won else 0.035, 0.7).from(-0.05).set_delay(0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	for button: Button in [el_button, el_side_button]:
		tween.tween_property(button, "scale", Vector2.ONE, 0.3).set_delay(0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var side: float = -1.0
	for cat: Sprite2D in el_team.get_children():
		_stand(cat)
		var place: float = cat.position.x
		cat.position.x += 700.0 * side
		tween.tween_property(cat, "position:x", place, 0.4).set_delay(0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		side = -side
	el_board.position.y -= 720.0
	show()
	await get_tree().create_timer(0.55, true, false, true).timeout


func _tween() -> Tween:
	var tween: Tween = create_tween()
	tweens.append(tween)
	return tween


## Lets a cat of the team jump for joy, or hang its head and sigh.
func _stand(cat: Sprite2D) -> void:
	var tall: float = absf(cat.scale.y)
	cat.modulate = Color.WHITE if won else GLOOMY
	cat.texture = TEAM[String(cat.name)][0 if won else 1]
	var wide: Vector2 = Vector2(signf(cat.scale.x), 1.0)
	cat.scale = wide * tall
	var ground: float = cat.get_meta("ground", cat.position.y)
	cat.set_meta("ground", ground)
	cat.position.y = ground
	var tween: Tween = _tween().set_loops()
	tween.tween_interval(randf_range(0.1, 0.7))
	if won:
		tween.tween_property(cat, "scale", wide * tall * Vector2(1.08, 0.9), 0.12)
		tween.tween_property(cat, "scale", wide * tall * Vector2(0.95, 1.06), 0.1)
		tween.parallel().tween_property(cat, "position:y", ground - randf_range(34.0, 52.0), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(cat, "position:y", ground, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(cat, "scale", wide * tall * Vector2(1.06, 0.93), 0.08)
		tween.tween_property(cat, "scale", wide * tall, 0.12)
	else:
		tween.tween_property(cat, "scale", wide * tall * Vector2(1.03, 0.9), 1.3).set_trans(Tween.TRANS_SINE)
		tween.tween_property(cat, "scale", wide * tall * Vector2(1.0, 0.95), 1.6).set_trans(Tween.TRANS_SINE)


## Counts a number up in the line below the review.
func _count(text: String, number: int) -> void:
	var tween: Tween = _tween()
	tween.tween_method(func(value: float) -> void: el_score.text = text.format([roundi(value)]), 0.0, float(number), 0.7)
	tween.tween_property(el_goal, "modulate:a", 1.0, 0.3).set_delay(0.3)


## Writes the review, after `delay` seconds.
func _write(delay: float) -> void:
	var tween: Tween = _tween()
	tween.tween_property(el_review, "visible_ratio", 1.0, 0.8).set_delay(delay)
	tween.tween_property(el_client, "modulate:a", 1.0, 0.25)


## Shows who is in the medal: first in the dark, then in the light. The note below says who it is.
func _introduce(delay: float) -> void:
	var normal: Vector2 = el_figure.scale
	el_figure.modulate = SILHOUETTE
	el_figure.position = el_medal.size / 2.0
	var tween: Tween = _tween()
	tween.tween_property(el_medal, "scale", Vector2.ONE, 0.35).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.35)
	tween.tween_callback(func() -> void:
		el_hello.play()
		if won:
			_sparkle(el_medal.global_position + el_medal.size / 2.0))
	tween.tween_property(el_figure, "modulate", Color.WHITE, 0.2)
	tween.parallel().tween_property(el_figure, "scale", normal, 0.45).from(normal * 1.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(el_side_rays, "modulate:a", 1.0, 0.4)
	tween.parallel().tween_property(el_note, "modulate:a", 1.0, 0.2).set_delay(0.1)
	tween.parallel().tween_property(el_note, "position:y", el_note.position.y, 0.35).from(el_note.position.y - 60.0).set_delay(0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_fidget)


## The new cat breathes calmly, the mouse trots on the spot with its loot.
func _fidget() -> void:
	var normal: Vector2 = el_figure.scale
	var tween: Tween = _tween().set_loops()
	if won:
		tween.tween_property(el_figure, "scale", normal * Vector2(1.02, 0.97), 0.8).set_trans(Tween.TRANS_SINE)
		tween.tween_property(el_figure, "scale", normal, 0.9).set_trans(Tween.TRANS_SINE)
	else:
		var middle: Vector2 = el_figure.position
		for way: float in [1.0, -1.0]:
			tween.tween_property(el_figure, "rotation", 0.05 * way, 0.13).set_trans(Tween.TRANS_SINE)
			tween.parallel().tween_property(el_figure, "position", middle + Vector2(3.0 * way, -4.0), 0.065)
			tween.tween_property(el_figure, "position", middle, 0.065)


## Lets small stars burst out of a point on the screen.
func _sparkle(point: Vector2) -> void:
	el_sparks.global_position = point
	el_sparks.restart()


func _on_StarRow_star_put(place: TextureRect) -> void:
	_sparkle(place.global_position + place.size / 2.0)


## Goes on: to the map after a win, for another try after a loss.
func _on_MainButton_pressed() -> void:
	if won:
		leave()
	else:
		play_again()


func _on_SideButton_pressed() -> void:
	if won:
		play_again()
	else:
		leave()


## Back to the level map, where the van drives to the next job.
func leave() -> void:
	_close()
	MainScene.open_map(get_tree())


func play_again() -> void:
	_close()
	get_tree().reload_current_scene()


func _close() -> void:
	Global.fade_in_game_volume()
	get_tree().paused = false
