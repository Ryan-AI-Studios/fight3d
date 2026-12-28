# Where the staff lies from the right palm: as a pose has it, drawn out for Long
# Staff, or left standing while he is on top of it.
extends RefCounted

const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")

## The tick from which a held move's staff runs out, how long it takes, and how
## much longer each end gets, in meters, and how much thicker the whole.
const GROW_FROM: float = 9.0
const GROW_TICKS: float = 10.0
const FRONT: float = 0.45
const REAR: float = 0.25
const THICKER: float = 0.15


## How far out the staff is at this time of a move, from 0 to 1. It draws back
## as the move ends.
static func grown(move: Dictionary, time: float) -> float:
	if int(move.grown) == 0:
		return 0.0
	return smoothstep(GROW_FROM, GROW_FROM + GROW_TICKS, time) \
			* (1.0 - smoothstep(float(move.total) - 9.0, float(move.total) - 1.0, time))


## Half the staff's length when it is this far out.
static func half(out: float) -> float:
	return MonkeyPose.HALF + (FRONT + REAR) * 0.5 * out


## How far the middle moves out from the hands, which stay where they are on the
## wrap, since the front runs out further than the rear.
static func shift(out: float) -> float:
	return (FRONT - REAR) * 0.5 * out


## [middle, along, grip] of a staff planted upright under the body, as far as
## planted has it there. body_y is how high the body is lifted.
static func stand(hand: Vector3, along: Vector3, grip: float, planted: float, length: float,
		body_y: float, lean: float = 0.0) -> Array:
	# lean tips the planted staff back about its foot, as when it is knocked away.
	var up := Vector3.UP.rotated(Vector3.BACK, lean)
	var foot := Vector3(0.0, -body_y, 0.0)
	var middle: Vector3 = (hand - along * grip).lerp(foot + up * length, planted)
	var way: Vector3 = along.slerp(up, planted) if along.dot(up) > -0.999 else up
	return [middle, way, (hand - middle).dot(way)]
