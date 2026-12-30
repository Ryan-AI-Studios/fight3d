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


## Ticks on this clock at the newest state seen.
func now() -> float:
	return float(_seen - _held.size())


## How far to draw from the older state toward this one: all the way into a
## freeze, or the pose kept through it would be one from part of the way.
func reach(newer: Dictionary, blend: float) -> float:
	return 1.0 if int(newer.freeze) > 0 and int(newer.scene_left) == 0 else blend


## True while fighter i's model is to keep its pose: the match is frozen and
## both fighters are as they were when it was posed. Posed again, what a pose
## takes from the one before would shift it by a few centimetres.
## moving says that something else poses him by the tick, as a scene does.
func holds(i: int, state: Dictionary, moving: bool) -> bool:
	var frozen: bool = int(state.freeze) > 0 and not moving
	var fighters: Array = state.fighters.map(func(fighter: Dictionary) -> Dictionary:
		var told: Dictionary = fighter.duplicate(true)
		for key: String in PRESSED:
			told.erase(key)
		return told)
	var same: bool = frozen and _posed[i] == fighters
	_posed[i] = fighters if frozen else []
	return same
