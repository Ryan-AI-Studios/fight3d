# What the tail does on its own, over the pose's curve: a slow wave from root to
# tip, a slope that drifts and now and then a flick of the tip. The motion is
# worked out from the view's tick and the player's number alone, so it stands
# still in a freeze; how much of it shows fades as he leaves and takes guard.
# For looks only.
extends RefCounted

## What he does that shows the whole layer: on guard, guarding and walking.
const STANDING: Array[String] = ["idle", "guard", "step"]
## And what shows a third of it: on the move the body is to lead.
const MOVING: Array[String] = ["dash", "run"]
const PART: float = 1.0 / 3.0
## Ticks the layer takes to come or go.
const FADE: float = 8.0
## The most the whole slope drifts, how far the wave bends the tail at its root
## and how much more at its tip, and how far it goes to the sides; radians.
const DRIFT: float = 0.16
const WAVE: float = 0.02
const GROWS: float = 0.14
const SIDE: float = 0.1
## A flick's height, the ticks out and back, and the ticks from one to the next,
## give or take this many.
const FLICK: float = 0.9
const OUT: float = 7.0
const BACK: float = 30.0
const EVERY: int = 300
const UNEVEN: int = 120
## Ticks a second.
const RATE: float = 60.0

var player: int = 0

var _share: float = 0.0
var _time: float = -INF


func reset() -> void:
	_share = 0.0
	_time = -INF


## Call with each pose; clock is the view's, in ticks.
func see(fighter: Dictionary, clock: float) -> void:
	var wanted: float = 0.0
	if fighter.attack == "":
		wanted = 1.0 if fighter.action in STANDING else PART if fighter.action in MOVING else 0.0
	if _time == -INF or clock < _time - 1.0:
		_share = wanted
	else:
		_share = move_toward(_share, wanted, clampf(clock - _time, 0.0, 6.0) / FADE)
	_time = clock


## What to add to the pose's rise and swing this far along the tail, 0 to 1.
func at(along: float) -> Vector2:
	if _share <= 0.0:
		return Vector2.ZERO
	# Two players start apart, or two of one fighter would move in step.
	var t: float = _time / RATE + player * 17.3
	var rise: float = DRIFT * (0.65 * sin(TAU * t / 7.3) + 0.35 * sin(TAU * t / 11.9 + 2.0))
	rise += (WAVE + GROWS * along) * (0.6 * sin(TAU * t / 2.7 - 3.0 * along)
			+ 0.4 * sin(TAU * t / 4.3 - 2.0 * along + 1.3))
	rise += FLICK * smoothstep(0.65, 1.0, along) * _flick()
	var swing: float = SIDE * along * sin(TAU * t / 3.7 - 2.5 * along + 0.7)
	return Vector2(rise, swing) * _share


# 0 to 1 and back while the tip flicks, 0 between.
func _flick() -> float:
	var tick: int = int(floorf(_time))
	var slot: int = tick / EVERY
	var start: int = slot * EVERY + hash(Vector2i(slot, player)) % UNEVEN
	var since: float = _time - float(start)
	if since < 0.0 or since > OUT + BACK:
		return 0.0
	return smoothstep(0.0, OUT, since) if since < OUT else 1.0 - smoothstep(OUT, OUT + BACK, since)
