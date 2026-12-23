class_name Sfx

## Keeps crowds from being deafening: when a blast hits thirty mice at once, only a few of the same sound start.

## Sounds of one kind that may start within `WINDOW` milliseconds. A few together still sound bigger than one.
const MAX_AT_ONCE: int = 3
const WINDOW: int = 70

static var _starts: Dictionary = {}


## Plays `player` unless enough sounds of the same `kind` have just started. Returns whether it did.
static func play_in_crowd(player: AudioStreamPlayer, kind: StringName) -> bool:
	var now: int = Time.get_ticks_msec()
	var recent: Array = _starts.get(kind, []).filter(func(at: int) -> bool: return now - at < WINDOW)
	var free: bool = recent.size() < MAX_AT_ONCE
	if free:
		recent.append(now)
		player.play()
	_starts[kind] = recent
	return free
