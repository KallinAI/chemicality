extends RefCounted

const HOME := Color("#a8f6e4")
const LAMP := Color("#ffc57e")
const REPLY_DELAY := 2.35
const PERIOD := 6.4

## Two short flashes with a dark interval. Both ends use the same clock.
static func flashes(seconds: float, reply := false) -> float:
	var t := fposmod(seconds, PERIOD) - (REPLY_DELAY if reply else 0.0)
	return _flash(t) + _flash(t - 0.52)


static func _flash(t: float) -> float:
	return smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.21, 0.34, t))
