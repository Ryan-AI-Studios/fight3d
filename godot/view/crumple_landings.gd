# When a crumple's knee, hip and shoulder meet the floor, for its sounds, dust
# and shake. Counted from the knockdown's event in ticks he moved, as a
# knockout's lying tick stands still. One each for the sounds and the effects.
extends RefCounted

const Units := preload("res://view/units.gd")

## Ticks after the blow at which each lands, as crumple_keys.gd poses them.
const KNEE: int = 11
const HIP: int = 14
const SHOULDER: int = 23

## Per fighter: whether his art crumples. Without it nothing here is used.
var crumples: Array = [false, false]
var _since: Array[int] = [-1, -1]
var _blows: Array = [null, null]
var _at: Array[int] = [0, 0]


## True if this knockdown is a crumple, to be told as it lands. blow is kept for
## the hip. A throw, a hit off the floor or one already laid down is none.
func begin(i: int, event: Dictionary, state: Dictionary, blow: Variant = null) -> bool:
	var fighter: Dictionary = state.fighters[i]
	if not crumples[i] or int(fighter.y) > 0 or fighter.get("off_perch", false) \
			or fighter.action != "fall" or int(fighter.action_tick) != 0:
		return false
	_since[i] = 0
	_at[i] = state.tick
	_blows[i] = blow if blow != null else event
	return true


## Once a tick: "knee", "hip" or "shoulder" for what lands now, or "". A tick
## told again, as after a rewind, counts for nothing.
func step(i: int, fighter: Dictionary, frozen: bool, tick: int) -> String:
	if _since[i] < 0 or tick <= _at[i]:
		return ""
	_at[i] = tick
	if frozen:
		return ""
	if not fighter.action in ["fall", "lie"]:
		_since[i] = -1
		return ""
	_since[i] += 1
	if _since[i] >= SHOULDER:
		_since[i] = -1
		return "shoulder"
	return "knee" if _since[i] == KNEE else ("hip" if _since[i] == HIP else "")


## The dust of it: the blow's own at the hip, a small puff at the other two.
func dust(effects: Node, i: int, fighter: Dictionary, frozen: bool, tick: int) -> void:
	var part: String = step(i, fighter, frozen, tick)
	if part == "":
		return
	var blow: Dictionary = (_blows[i] as Dictionary).duplicate()
	blow.position = Units.point(fighter.x, 0, fighter.z)
	blow.target = blow.position
	if part != "hip":
		blow.kind = "land"
		blow.strength = 0.2
	effects.play(blow)


func clear() -> void:
	_since = [-1, -1]
	_blows = [null, null]
