extends SceneTree

## Gameplay test harness (not shipped): the songs of the title, the level map and the levels. Checks that the first
## lightning starts the title song and the others strike on its big hits, that each screen has its own song with a fade between them, and that every song loops,
## the ones made by tools/music/build_music.py without a gap.

const MAIN: String = "res://scenes/maps/MainScene.tscn"

var _failures: int = 0


func _init() -> void:
	_safety_timeout()
	call_deferred("_run")


func _safety_timeout() -> void:
	await create_timer(30.0, true, false, true).timeout
	print("PLAYTEST MUSIC TIMEOUT: process exceeded safety limit")
	quit(1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PLAYTEST MUSIC ok: ", label)
	else:
		_failures += 1
		print("PLAYTEST MUSIC FAIL: ", label)


func _open() -> Node:
	if is_instance_valid(current_scene):
		current_scene.free()
	var main: Node = (load(MAIN) as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	return main


func _run() -> void:
	await _check_lightning()
	await _check_hits()
	await _check_screens()
	await _check_after_battle()
	_check_songs()
	print("PLAYTEST MUSIC %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_lightning() -> void:
	var main: Node = _open()
	var title: AudioStreamPlayer = main.get_node("AudioTitle")
	var curtain: ColorRect = main.get_node("CanvasLayer/Curtain")
	var fade: float = main.get("fade_in")
	_check(not title.playing and curtain.visible and curtain.color.a == 1.0, "the title starts dark and silent")
	var struck: Array[float] = []
	main.get_node("CanvasLayer/Painting").struck.connect(func(_power: float) -> void: struck.append(curtain.color.a if curtain.visible else 0.0))
	await create_timer(fade * 0.5).timeout
	_check(not title.playing and struck.is_empty() and curtain.color.a > 0.1 and curtain.color.a < 0.9, "halfway through the fade it is still silent (dark %.2f)" % curtain.color.a)
	while struck.is_empty():
		await process_frame
	_check(struck[0] == 0.0, "the first lightning waits until the title is there in full")
	_check(title.playing, "the first lightning starts the title song")
	_check(not (main.get_node("AudioMap") as AudioStreamPlayer).playing, "the song of the map does not play on the title")
	await create_timer(0.5).timeout
	var before: float = title.get_playback_position()
	main.get_node("CanvasLayer/Painting").struck.emit(1.0)
	await create_timer(0.2).timeout
	_check(before > 0.0 and title.get_playback_position() > before, "later lightning does not start it again")


## Plays the song around some of its hits, two of them close together and one after the song went back to where it loops.
func _check_hits() -> void:
	var painting: Node = current_scene.get_node("CanvasLayer/Painting")
	var title: AudioStreamPlayer = current_scene.get_node("AudioTitle")
	var hits: PackedVector2Array = painting.get("song_hits")
	var length: float = title.stream.get_length()
	var in_order: bool = hits.size() > 0
	for i: int in range(hits.size()):
		in_order = in_order and hits[i].x < length and hits[i].y > 0.0 and hits[i].y <= 1.0 and (i == 0 or hits[i].x > hits[i - 1].x)
	_check(in_order, "the %d hits of the title song are in order and inside of it" % hits.size())
	var strikes: Array[float] = []
	var note: Callable = func(_power: float) -> void:
		strikes.append(title.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())
	painting.connect("struck", note)
	var closest: int = 1
	for i: int in range(2, hits.size()):
		if hits[i].x - hits[i - 1].x < hits[closest].x - hits[closest - 1].x:
			closest = i
	var loop_offset: float = (title.stream as AudioStreamOggVorbis).loop_offset
	for part: Vector2 in [Vector2(hits[1].x - 0.5, 1.0), Vector2(hits[closest - 1].x - 0.3, 1.2), Vector2(length - 0.4, 1.0)]:
		strikes.clear()
		title.seek(part.x)
		await create_timer(part.y).timeout
		var expected: Array[float] = []
		for hit: Vector2 in hits:
			var after: float = hit.x - part.x if hit.x > part.x else length - part.x + hit.x - loop_offset
			if hit.x >= loop_offset and after > 0.05 and after < part.y - 0.1:
				expected.append(hit.x)
		var furthest: float = 0.0
		for i: int in range(mini(strikes.size(), expected.size())):
			# The bolt of a hit right after the jump starts before it.
			var off: float = strikes[i] + painting.get("FLASH_LEAD") - expected[i]
			furthest = maxf(furthest, minf(absf(off), absf(off - length + loop_offset)))
		_check(expected.size() > 0 and strikes.size() == expected.size() and furthest < 0.04,
			"from %.2f s on lightning strikes with the hits at %s (%d strikes, at most %.3f s off)" % [part.x, expected, strikes.size(), furthest])
	painting.set("calm", true)
	strikes.clear()
	title.seek(hits[1].x - 0.3)
	await create_timer(0.6).timeout
	_check(strikes.is_empty(), "no lightning while a menu lies over the title")
	painting.set("calm", false)
	painting.disconnect("struck", note)


func _check_screens() -> void:
	var main: Node = current_scene
	var title: AudioStreamPlayer = main.get_node("AudioTitle")
	var map: AudioStreamPlayer = main.get_node("AudioMap")
	var fade: float = main.music_fade
	main._on_MainMenu_play_pressed()
	await create_timer(fade * 0.5).timeout
	_check(map.playing and title.playing and title.volume_linear < 0.9, "the title song fades out under the one of the map")
	var before: float = title.get_playback_position()
	main._on_LevelMap_back_pressed()
	await create_timer(fade + 0.3).timeout
	_check(title.get_playback_position() > before and is_equal_approx(title.volume_linear, 1.0), "going back at once brings it back where it was")
	_check(not map.playing, "and stops the song of the map")
	main._on_MainMenu_play_pressed()
	await create_timer(fade + 0.3).timeout
	_check(map.playing and is_equal_approx(map.volume_linear, 1.0) and not title.playing, "after the fade only the song of the map plays")
	main._on_LevelMap_back_pressed()
	await create_timer(fade + 0.3).timeout
	_check(title.playing and is_equal_approx(title.volume_linear, 1.0) and not map.playing, "back on the title only its song plays")


func _check_after_battle() -> void:
	(load("res://scenes/UI/MainScene.gd") as GDScript).set("starts_on_map", true)
	var main: Node = _open()
	await create_timer(0.8).timeout
	_check((main.get_node("AudioMap") as AudioStreamPlayer).playing, "after a battle the map has its song")
	_check(not (main.get_node("AudioTitle") as AudioStreamPlayer).playing, "and the title song stays silent there")


## How alike half a second of two recordings is, 1 for the same. `from` is where the first one starts.
func _compare(heard: PackedVector2Array, from: int, expected: PackedVector2Array) -> float:
	var both: float = 0.0
	var one: float = 0.0
	var two: float = 0.0
	for i: int in range(2000, 22000, 7):
		var a: float = heard[from + i].x
		var b: float = expected[i].x
		both += a * b
		one += a * a
		two += b * b
	return both / sqrt(one * two + 0.000001)


## Every song once, however many screens and levels share it.
func _check_songs() -> void:
	var songs: Dictionary[AudioStream, String] = {}
	for player: String in ["AudioTitle", "AudioMap"]:
		songs[(current_scene.get_node(player) as AudioStreamPlayer).stream] = player
	var levels: Array = root.get_node("GameData").get("LEVELS")
	for level: String in levels:
		var map: Node = (load("res://scenes/maps/%s.tscn" % level) as PackedScene).instantiate()
		var song: AudioStream = (map.get_node("AudioMusic") as AudioStreamPlayer).stream
		songs[song] = songs[song] + ", " + level if songs.has(song) else level
		map.free()
	for song: AudioStream in songs:
		var file: String = "%s (%s)" % [song.resource_path.get_file(), songs[song]]
		if song is AudioStreamOggVorbis:
			_check_loop(song as AudioStreamOggVorbis, file)
		else:
			_check(song.get("loop") == true, "%s loops" % file)


## Plays the end of a song and compares what follows with the place where it should go on.
func _check_loop(song: AudioStreamOggVorbis, file: String) -> void:
	var rate: float = AudioServer.get_mix_rate()
	_check(song.loop and song.loop_offset > 0.0, "%s loops, without its opening" % file)
	var lead: int = int(rate)
	var end: AudioStreamPlayback = song.instantiate_playback()
	end.start(song.get_length() - 1.0)
	var heard: PackedVector2Array = end.mix_audio(1.0, lead * 2)
	var again: AudioStreamPlayback = song.instantiate_playback()
	again.start(song.loop_offset)
	var expected: PackedVector2Array = again.mix_audio(1.0, lead)
	_check(end.is_playing(), "it goes on after its end")
	# Players may differ by a few samples in where they start, so the best of the near places counts.
	var best: float = 0.0
	var best_shift: int = 0
	for shift: int in range(-60, 61):
		var match_here: float = _compare(heard, lead + shift, expected)
		if match_here > best:
			best = match_here
			best_shift = shift
	_check(best > 0.98, "with the same music as after its opening (match %.3f, %d samples off)" % [best, best_shift])
	var quietest: float = INF
	for from: int in range(lead - 8820, lead + 8820, 441):
		var power: float = 0.0
		for i: int in range(from, from + 882):
			power += heard[i].length_squared()
		quietest = minf(quietest, sqrt(power / 882.0))
	_check(quietest > 0.003, "and without a gap (quietest moment %.4f)" % quietest)
