# Where the staff lies from the right palm: as a pose has it, drawn out for Long
# Staff, or left standing while he is on top of it.
extends RefCounted

const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")

## The tick from which a held move's staff runs out, how long it takes, and how
## much longer it gets, in meters.
const GROW_FROM: float = 9.0
const GROW_TICKS: float = 10.0
const GROWN: float = 0.7


## How far out the staff is at this time of a move, from 0 to 1. It draws back
## as the move ends.
static func grown(move: Dictionary, time: float) -> float:
	if int(move.grown) == 0:
		return 0.0
	return smoothstep(GROW_FROM, GROW_FROM + GROW_TICKS, time) \
			* (1.0 - smoothstep(float(move.total) - 9.0, float(move.total) - 1.0, time))


## Half the staff's length when it is this far out.
static func half(out: float) -> float:
	return MonkeyPose.HALF + GROWN * 0.5 * out


## How much the grips move back, measured from the middle, so that only the far
## end runs out: the butt and the hands stay put.
static func shift(out: float) -> float:
	return GROWN * 0.5 * out


## [middle, along, grip] of a staff planted upright under the body, as far as
## planted has it there. body_y is how high the body is lifted.
static func stand(hand: Vector3, along: Vector3, grip: float, planted: float, length: float,
		body_y: float) -> Array:
	var middle: Vector3 = (hand - along * grip).lerp(Vector3(0.0, length - body_y, 0.0), planted)
	var way: Vector3 = along.slerp(Vector3.UP, planted) if along.dot(Vector3.UP) > -0.999 \
			else Vector3.UP
	return [middle, way, (hand - middle).dot(way)]
