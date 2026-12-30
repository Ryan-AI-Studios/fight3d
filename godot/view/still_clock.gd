# What the view goes by while a blow holds the match still: a clock that stops,
# so that nothing it eases on its own (a hand letting go, a shoulder settling)
# moves in a freeze, and whether a model is to keep the pose it was given.
extends RefCounted

## What of a fighter only tells of buttons, which are read in a freeze too.
const PRESSED: Array[String] = ["presses", "buffers", "throw_press"]

# The ticks up to the newest seen at which nothing stepped.
var _held: Array[int] = []
var _seen: int = -1
var _frozen: bool = false
var _drawn: int = 0
# Per fighter, both fighters as they were when its model was posed, or [].
var _posed: Array[Array] = [[], []]


## Call with every state, in order; time gone back takes its ticks with it.
func see(state: Dictionary) -> void:
	var tick: int = int(state.tick)
	while not _held.is_empty() and _held.back() > tick:
		_held.pop_back()
	if _frozen and tick == _seen + 1 and (_held.is_empty() or _held.back() < tick):
		_held.append(tick)
	_seen = tick
	# A scene runs on its own count while the freeze waits.
	_frozen = int(state.freeze) > 0 and int(state.scene_left) == 0


## Ticks on this clock for a picture this far from the newest state seen. A
## freeze is drawn a tick behind, but the tick that brought the blow did pass.
func now(into: float) -> float:
	return float(_seen - _held.size()) + (0.0 if _frozen else into)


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
	return true


## How far to draw from the older state toward this one: all the way into a
## freeze, or the pose kept through it would be one from part of the way.
func reach(newer: Dictionary, blend: float) -> float:
	return 1.0 if int(newer.freeze) > 0 and int(newer.scene_left) == 0 else blend


## How often fighter i's model is to be posed for this picture. Not at all while
## the match is frozen and both fighters are as they were when it was posed.
## Twice as a freeze takes hold: a pose takes some from the one before, so one
## made from the blow's own is the one that stays put, and does not snap when
## the match goes on. moving says that something else poses him by the tick, as
## a scene does.
func poses(i: int, state: Dictionary, moving: bool) -> int:
	var frozen: bool = int(state.freeze) > 0 and not moving
	var fighters: Array = _told(state)
	var same: bool = frozen and _posed[i] == fighters
	_posed[i] = fighters if frozen else []
	return 0 if same else (2 if frozen else 1)


static func _told(state: Dictionary) -> Array:
	return state.fighters.map(func(fighter: Dictionary) -> Dictionary:
		var told: Dictionary = fighter.duplicate(true)
		for key: String in PRESSED:
			told.erase(key)
		return told)
