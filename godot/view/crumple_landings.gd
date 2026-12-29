# When a crumple's knee, hip and shoulder meet the floor, for its sounds, dust
# and shake. Told from the states alone, as fall_record.gd tells a crumple, so a
# rewound match hears each of them again at its own tick. One each for the sounds
# and the effects, as each is shown the states by itself.
extends RefCounted

const FallRecord := preload("res://view/fall_record.gd")
const Keys := preload("res://view/model/crumple_keys.gd")
const Units := preload("res://view/units.gd")

## Ticks of the fall, and of the lying after it, at which each lands, as
## crumple_keys.gd poses them.
const KNEE: int = 11
const HIP: int = 14
const SHOULDER: int = 23

## Per fighter: whether his art crumples. Without it nothing here is used.
var crumples: Array = [false, false]
var _falls := FallRecord.new()
## The blows that struck each down, as the effects show them.
var _blows: Array = [null, null]


## Once a tick, before the tick's events.
func observe(state: Dictionary) -> void:
	_falls.observe(state)


## Whether he is down in a crumple, so that its knockdown is told as he lands.
func crumpled(i: int) -> bool:
	return crumples[i] and _falls.of(i).has("left")


## "knee", "hip" or "shoulder" for what lands with this state, or "". A hit's
## freeze holds him, so nothing lands in it.
func part(i: int, state: Dictionary) -> String:
	var fighter: Dictionary = state.fighters[i]
	if not crumpled(i) or int(state.freeze) > 0:
		return ""
	var down: int = fighter.action_tick
	if fighter.action == "lie":
		# A knockout's tick stands still: counted from when he began to lie.
		var began: int = _falls.of(i).lie
		if int(fighter.health) <= 0:
			down = int(state.tick) - began if began >= 0 else -Keys.FALL
		down += Keys.FALL
	elif fighter.action != "fall":
		return ""
	if fighter.action == "lie":
		return "shoulder" if down == SHOULDER else ""
	return "knee" if down == KNEE else ("hip" if down == HIP else "")


## Keeps a crumple's blow for the hip, and says whether it was one.
func keep(i: int, blow: Dictionary) -> bool:
	if not crumpled(i):
		return false
	_blows[i] = blow
	return true


## The dust of it: the blow's own at the hip, a small puff at the other two.
func dust(effects: Node, i: int, state: Dictionary) -> void:
	var what: String = part(i, state)
	if what == "" or _blows[i] == null:
		return
	var blow: Dictionary = (_blows[i] as Dictionary).duplicate()
	var fighter: Dictionary = state.fighters[i]
	blow.position = Units.point(fighter.x, 0, fighter.z)
	blow.target = blow.position
	if what != "hip":
		blow.kind = "land"
		blow.strength = 0.2
	effects.play(blow)
