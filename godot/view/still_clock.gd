# The clock for what the view eases on its own, such as a hand letting go or a
# shoulder settling: the match's ticks, less those a blow holds it still, so
# that nothing moves in a freeze. It also says when a model is to keep its pose.
extends RefCounted

## What of a fighter a pose goes by. His input buffer changes even in a freeze.
const POSED_BY: Array[String] = ["action", "action_tick", "attack", "attack_tick", "x", "y", "z",
		"facing"]

var _stopped: int = 0
var _seen: int = -1
# Per fighter, what its model was last posed for in a freeze, or [].
var _posed: Array[Array] = [[], []]


## True while the freeze that fighter i was posed in goes on: posed again, what
## a pose takes from the one before would shift it by a few centimetres.
func holds(i: int, state: Dictionary, fighter: Dictionary) -> bool:
	var frozen: bool = int(state.freeze) > 0
	var now: Array = POSED_BY.map(func(key: String) -> Variant: return fighter[key])
	var same: bool = frozen and _posed[i] == now
	_posed[i] = now if frozen else []
	return same


## Ticks on this clock at the newer of two states that follow each other.
func at(older: Dictionary, newer: Dictionary) -> float:
	var tick: int = int(newer.tick)
	# Time gone back, or a new match: it counts afresh, and never below zero.
	if tick < _seen:
		_stopped = 0
	if int(older.freeze) > 0 and _seen >= 0:
		_stopped += maxi(tick - _seen, 0)
	_seen = tick
	return float(tick - _stopped)
