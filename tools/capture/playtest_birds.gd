extends "res://tools/capture/map_playtest.gd"

## Checks the birds that fly over the level map: that flocks come and go, cross what a phone shows, look where they fly,
## and that their shadows lie on the ground.
##
##     python tools/capture/run_playtests.py birds

const STEP: float = 1.0 / 30.0
## The part of the map a phone shows.
const PHONE: Rect2 = Rect2(135.0, 261.0, 1664.0, 768.0)


func _test() -> void:
	_win(2)
	var map: Node = await _open_map()
	var birds: MapBirds = map.el_birds
	_check(birds.flock.is_empty() and birds.wait > 0.0, "the sky is empty at first")
	for i: int in range(ceili(birds.first_pause.y / STEP) + 1):
		birds._process(STEP)
	_check(not birds.flock.is_empty(), "a flock comes by itself")
	_check(birds.ground.get_index() < map.get_node("Stage/Stops").get_index(), "the shadows lie below the levels")
	_check(birds.get_index() > map.el_van.get_index() and birds.get_index() < map.el_start.get_index(), "the birds fly above the van, but not over the start button")

	var sizes: Array[int] = []
	var outside: bool = true
	var shortest_visit: float = INF
	var farthest: float = 0.0
	var most_wrong: float = 0.0
	var most_turned: float = 0.0
	var left_behind: int = 0
	var gliding: int = 0
	var beating: int = 0
	var shadows_right: bool = true
	for flight: int in range(24):
		birds.launch()
		sizes.append(birds.flock.size())
		var visit: float = 0.0
		var places: Array[Vector2] = []
		for bird: MapBirds.Bird in birds.flock:
			outside = outside and not Rect2(Vector2.ZERO, MapBirds.MAP_SIZE).has_point(bird.body.position)
			places.append(bird.body.position)
		var time: float = 0.0
		while not birds.flock.is_empty() and time < 90.0:
			var last: Array[Vector2] = places.duplicate()
			birds._process(STEP)
			time += STEP
			visit += STEP if not birds.flock.is_empty() and PHONE.has_point(birds.flock[0].body.position) else 0.0
			for i: int in range(birds.flock.size()):
				var bird: MapBirds.Bird = birds.flock[i]
				places[i] = bird.body.position
				var step: Vector2 = places[i] - last[i]
				farthest = maxf(farthest, step.length())
				gliding += 1 if bird.gliding else 0
				beating += 0 if bird.gliding else 1
				var shadow: Vector2 = bird.shade.position - bird.body.position
				shadows_right = shadows_right and shadow.x > 0.0 and shadow.y > shadow.x and bird.shade.frame == bird.body.frame
				most_turned = maxf(most_turned, absf(bird.body.rotation))
				if not Rect2(Vector2.ZERO, MapBirds.MAP_SIZE).has_point(places[i]):
					continue
				var heading: float = floorf(bird.body.frame / float(MapBirds.BEATS + 1)) * TAU / MapBirds.HEADINGS
				var looks: Vector2 = Vector2(cos(heading), -sin(heading) * sin(MapBirds.ELEVATION)).rotated(bird.body.rotation)
				most_wrong = maxf(most_wrong, absf(looks.angle_to(step)))
		left_behind += 0 if birds.flock.is_empty() else 1
		shortest_visit = minf(shortest_visit, visit)
	await process_frame
	_check(sizes.min() >= birds.birds.x and sizes.max() <= birds.birds.y and sizes.min() < sizes.max(), "flocks differ in size (%d to %d)" % [sizes.min(), sizes.max()])
	_check(outside, "they come from beyond the painting")
	_check(shortest_visit > 6.0, "each crosses what a phone shows (%.0f s at least)" % shortest_visit)
	_check(farthest < birds.speed * STEP * 1.7, "no bird jumps (%.1f pixels a frame at most)" % farthest)
	_check(rad_to_deg(most_wrong) < 12.0, "they look where they fly (%.0f degrees off at most)" % rad_to_deg(most_wrong))
	_check(rad_to_deg(most_turned) < 15.0, "their pictures hardly need turning (%.0f degrees at most)" % rad_to_deg(most_turned))
	_check(gliding > beating / 10 and beating > gliding, "they glide now and then (%.0f%% of the time)" % (100.0 * gliding / (gliding + beating)))
	_check(shadows_right, "their shadows fall to the lower right, like all others")
	_check(left_behind == 0 and birds.get_child_count() == 0 and birds.ground.get_child_count() == 0, "nothing of a flock stays when it is gone")
	_check(birds.wait >= birds.pause.x, "the next one takes a while")

	birds.launch()
	map.call("_on_BackButton_pressed")
	await create_timer(0.8).timeout
	var flown: float = birds.flown
	birds._process(1.0)
	_check(birds.flown == flown, "they do not fly while the map is hidden")
