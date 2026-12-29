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
## How far the front hand is from its shoulder in a long blow, in meters.
const FRONT_ARM: float = 0.64


## The blows with the end of the staff, whose front arm is all but straight.
const THRUSTS: Array[String] = ["Jade Pillar", "Stone Poke", "Stone Rhythm", "Toe Crusher"]


## What an attack asks of the arms at this time of it: x, how much it is a thrust
## being struck, and y, how far it is from its blow, where an elbow may give way
## to spare a wrist.
static func phase(move: Dictionary, time: float) -> Vector2:
	var first: float = float(move.start) - 1.0
	var last: float = first + float(move.live)
	var thrust: float = 0.0
	if move.name in THRUSTS:
		thrust = smoothstep(first - 5.0, first, time) * (1.0 - smoothstep(last + 2.0, last + 10.0, time))
	return Vector2(thrust, maxf(1.0 - smoothstep(first - 3.0, first, time),
			smoothstep(last, last + 3.0, time)))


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


## How much a long blow is being struck at this time of a move, from 0 to 1.
static func striking(move: Dictionary, time: float) -> float:
	var start: float = float(move.start)
	var end: float = start + float(move.live)
	return grown(move, time) * smoothstep(start - 8.0, start - 2.0, time) \
			* (1.0 - smoothstep(end + 3.0, end + 10.0, time))


## Where along the staff the front hand holds, from its middle: in a long blow it
## slides out until that arm is all but straight. from is the front shoulder.
static func front_grip(grips: Vector2, tip: float, middle: Vector3, along: Vector3,
		from: Vector3, weight: float) -> float:
	var apart: Vector3 = middle - from
	var back: float = apart.dot(along)
	var under: float = back * back - apart.length_squared() + FRONT_ARM * FRONT_ARM
	if weight <= 0.0 or under <= 0.0:
		return grips.y
	return lerpf(grips.y, clampf(sqrt(under) - back, grips.x + 0.2, tip), weight)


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
