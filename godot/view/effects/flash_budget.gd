# Keeps bright full-picture flashes under three in any second, and keeps their
# count the same however the game is rewound or how fast frames arrive.
extends RefCounted

const PER_SECOND: int = 2
const WINDOW: float = 1.0
## Added so that a second summed up from frame times still counts as a second.
const SLACK: float = 0.000001

var _granted := PackedFloat64Array([-10.0, -10.0])
var _next: int = 0


## now is seconds since the effects started. True means this flash may happen.
func take(now: float) -> bool:
	if now - _granted[_next] <= WINDOW + SLACK:
		return false
	_granted[_next] = now
	_next = (_next + 1) % PER_SECOND
	return true
