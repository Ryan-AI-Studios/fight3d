# When a crumple's knee, hip and shoulder meet the floor, for its sounds, dust
# and shake. Told from the states alone, as fall_record.gd tells a crumple, so a
# rewound match hears each of them again at its own tick. One each for the sounds
# and the effects, as each is shown the states by itself.
extends RefCounted

const FallRecord := preload("res://view/fall_record.gd")
const Units := preload("res://view/units.gd")

## Ticks since the blow, as fighter.down_ticks counts them, at which each
## lands, as crumple_keys.gd poses them.
const KNEE: int = 11
const HIP: int = 14
const SHOULDER: int = 23

## Per fighter: whether his art crumples. Without it nothing here is used.
var crumples: Array = [false, false]
## The blows that struck each down, as the effects show them.
var _blows: Array = [null, null]


## Whether he is down in a crumple, so that its knockdown is told as he lands.
func crumpled(i: int, state: Dictionary) -> bool:
	return crumples[i] and FallRecord.of(state.fighters[i]).has("left")


## "knee", "hip" or "shoulder" for what lands with this state, or "". A hit's
## freeze and a held scene hold him, so nothing lands in them.
func part(i: int, state: Dictionary) -> String:
	if not crumpled(i, state) or int(state.freeze) > 0 or int(state.scene_left) > 0:
		return ""
	var fighter: Dictionary = state.fighters[i]
	if not fighter.action in ["fall", "lie"]:
		return ""
	match int(fighter.down_ticks):
		KNEE:
			return "knee"
		HIP:
			return "hip"
		SHOULDER:
			return "shoulder"
	return ""


## Keeps a crumple's blow for the hip, and says whether it was one.
func keep(i: int, blow: Dictionary, state: Dictionary) -> bool:
	if not crumpled(i, state):
		return false
	_blows[i] = blow
	return true


## The dust of it: the blow's own at the hip, a small puff at the other two.
func dust(effects: Node, i: int, state: Dictionary) -> void:
	# A blow is kept for its own fall only.
	if not crumpled(i, state):
		_blows[i] = null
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
