# What the view goes by while a blow holds the match still: a clock that stops,
# so that nothing it eases on its own (a hand letting go, a shoulder settling)
# moves in a freeze, and whether a model is to keep the pose it was given.
extends RefCounted

const StruckLow := preload("res://view/struck_low.gd")

## What of a fighter only tells of buttons, which are read in a freeze too.
const PRESSED: Array[String] = ["presses", "buffers", "throw_press"]

# The ticks up to the newest seen at which nothing stepped.
var _held: Array[int] = []
## What now() last said.
var last: float = -INF
var _seen: int = -1
var _frozen: bool = false
var _jumps: int = 0
var _drawn: int = 0
# Per fighter, both fighters as they were when its model was posed, or [].
var _posed: Array[Array] = [[], []]
# Both fighters in the picture being drawn, if it is frozen, or [].
var _now: Array = []


## Call with every state, in order; time gone back takes its ticks with it.
func see(state: Dictionary) -> void:
	var tick: int = int(state.tick)
	# match_view.draw_between observes the older state and then the newer for every
	# picture, so the state before the newest comes again: one back is no jump.
	if _seen >= 0 and (tick < _seen - 1 or tick > _seen + 1):
		_jumps += 1
	while not _held.is_empty() and _held.back() > tick:
		_held.pop_back()
	if _frozen and tick == _seen + 1 and (_held.is_empty() or _held.back() < tick):
		_held.append(tick)
	_seen = tick
	# A scene runs on its own count while the freeze waits.
	_frozen = int(state.freeze) > 0 and int(state.scene_left) == 0


## Ticks on this clock for a picture this far from the newest state seen. Call
## once a picture. A freeze is drawn a tick behind, but the tick that brought the
## blow did pass, so the first pictures after it, part of the way through a tick
## that steps nothing, say the same: the clock only falls when time goes back.
func now(newer: Dictionary, into: float) -> float:
	_now = _told(newer) if int(newer.freeze) > 0 else []
	last = maxf(last, float(_seen - _held.size()) + (0.0 if _frozen else into))
	return last


## What a model is told of the blow fighter i is making and of the other: how
## far he is drawn low, and which blow it is (who, the move, the tick it began counted
## without the freezes, and the jumps in time so far). No blow is named to a
## view that was not shown the states in order.
func seen_of(newer: Dictionary, i: int) -> Dictionary:
	var fighter: Dictionary = newer.fighters[i]
	var blow: Array = []
	if _seen == int(newer.tick):
		blow = [i, fighter.attack, _seen - _held.size() - int(fighter.attack_tick), _jumps]
	var other: Dictionary = newer.fighters[1 - i]
	var low: float = 1.0 if other.action == "duck" else StruckLow.share(other, float(other.action_tick))
	return {"low": low, "blow": blow}


## True when the state to draw is earlier than the last one drawn: what the
## models remember is from a time that has not happened. Not so back inside the
## freeze they are being held in.
func went_back(newer: Dictionary) -> bool:
	var back: bool = int(newer.tick) < _drawn
	_drawn = int(newer.tick)
	if not back or int(newer.freeze) > 0 and _posed[0] == _told(newer):
		return false
	# The models forget, so what they were posed for no longer counts.
	_posed = [[], []]
	last = -INF
	return true


## How far to draw from the older state toward this one: all the way into a
## freeze, or the pose kept through it would be one from part of the way.
func reach(newer: Dictionary, blend: float) -> float:
	return 1.0 if int(newer.freeze) > 0 and int(newer.scene_left) == 0 else blend


## True while fighter i's model is to keep its pose: the match is frozen and both
## fighters are as they were when it was posed. moving says that something else
## poses him by the tick, as a scene does.
func holds(i: int, moving: bool) -> bool:
	var frozen: bool = not _now.is_empty() and not moving
	var same: bool = frozen and _posed[i] == _now
	_posed[i] = _now if frozen else []
	return same


static func _told(state: Dictionary) -> Array:
	return state.fighters.map(func(fighter: Dictionary) -> Dictionary:
		var told: Dictionary = fighter.duplicate(true)
		for key: String in PRESSED:
			told.erase(key)
		return told)
