# Where a person's elbow can be: how it hangs from the line from shoulder to
# hand, and the trunk it cannot pass into. Both are read in the chest's space.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const BodyShape := preload("res://view/model/body_shape.gd")

## The elbow's angle from hanging, least, usual and most, in degrees: with the
## hand below the shoulder, and with it up by the head, where the elbow goes out.
const LOW_ANGLES := Vector3(-20.0, 20.0, 75.0)
const HIGH_ANGLES := Vector3(45.0, 65.0, 100.0)
## A hand this far above the shoulder is all the way up, in meters.
const UP: float = 0.25
## Where along the forearm the trunk is minded; nearer the hand is the hilt's own place.
const ALONG: Array[float] = [0.0, 0.2, 0.4, 0.6, 0.75]
## Half an arm's thickness: how close a bone's middle comes to the trunk.
const ARM: float = 0.03
## An elbow nearer the line than this has no direction: the arm is straight.
const STRAIGHT: float = 0.02
const SLICE: float = BodyShape.SLICE
## The furthest a hilt is moved out from the body, for an arm that is in it.
const FURTHEST: float = 0.14
## An angle kept from the last answer is at most this much further out than needed.
const STICKS: float = 5.0
const BONES: Array[String] = BodyShape.BONES

## The trunk as measured from the model at rest, bottom up: [height, forward of
## the middle, half depth, half width], in the stand-in's space.
var _carried: Array = []
var _count: int = 0
var slices: Array = []
## The head and the hair on it as one ball: its middle from the head's bone at
## rest, and its radius, in meters. None where the radius is 0.
var skull := Vector3.ZERO
var radius: float = 0.0
## How many points the trunk and head have been asked about.
var asked_of: int = 0
var _skull_at := Vector3.ZERO
var _posed: Array = []
## cleared()'s last question and answer for each arm.
var _said: Array = [[], []]
var _posed_for: Array = []


## The two ways an elbow can stand off the line from shoulder to hand: hanging,
## and square to that, outward. side is 1 for the right arm and -1 for the left.
## Hanging is carried along from an arm stretched ahead, where it is down, by the
## shortest turn: back with the arm down, forward with it overhead.
static func ways(shoulder: Vector3, hand: Vector3, chest: Basis, side: float) -> Array[Vector3]:
	var line: Vector3 = (chest.inverse() * (hand - shoulder)).normalized()
	# No turn to straight back is the shortest: no move holds a hand near there.
	var hang: Vector3 = Vector3.DOWN
	if line.x > -0.999:
		hang = Quaternion(Vector3.RIGHT, line) * Vector3.DOWN
	hang = chest * hang
	return [hang, hang.cross(chest * line).normalized() * side]


## The least, usual and most an elbow stands from hanging with the hand here.
static func limits(shoulder: Vector3, hand: Vector3, chest: Basis, side: float) -> Vector3:
	var to: Vector3 = hand - shoulder
	# Up, and not out to its own side.
	var raised: float = smoothstep(0.0, UP, to.dot(chest.y)) \
			* smoothstep(-0.25, -0.05, -side * to.dot(chest.z))
	return LOW_ANGLES.lerp(HIGH_ANGLES, raised)


## The angle of the elbow from hanging, out being positive, in degrees, or NAN
## for a straight arm.
static func angle(shoulder: Vector3, elbow: Vector3, hand: Vector3, chest: Basis,
		side: float) -> float:
	var off: Vector3 = _square(elbow - shoulder, (hand - shoulder).normalized())
	if off.length() < STRAIGHT:
		return NAN
	var both: Array[Vector3] = ways(shoulder, hand, chest, side)
	return rad_to_deg(atan2(off.dot(both[1]), off.dot(both[0])))


## What an elbow may do with the hand here: the two ways, hang and out, and the
## least, most and usual angle between them, in radians.
static func span(shoulder: Vector3, hand: Vector3, chest: Basis, side: float) -> Array:
	var both: Array[Vector3] = ways(shoulder, hand, chest, side)
	var held: Vector3 = limits(shoulder, hand, chest, side)
	return [both[0], both[1], deg_to_rad(held.x), deg_to_rad(held.z), deg_to_rad(held.y)]


## Which way an elbow goes asked to stand this far from its usual place, in degrees.
static func toward(held: Array, asked: float) -> Vector3:
	var within: float = clampf(float(held[4]) + deg_to_rad(asked), held[2], held[3])
	return (held[0] as Vector3) * cos(within) + (held[1] as Vector3) * sin(within)


static func pole(shoulder: Vector3, hand: Vector3, chest: Basis, side: float, asked: float) -> Vector3:
	return toward(span(shoulder, hand, chest, side), asked)


## The elbow of an arm of these lengths, with the hand here and the elbow so asked.
static func elbow_at(shoulder: Vector3, hand: Vector3, chest: Basis, side: float, asked: float,
		upper: float, lower: float) -> Vector3:
	var along: Vector3 = _spread(shoulder, hand, upper, lower)
	return shoulder + (along + pole(shoulder, hand, chest, side, asked)
			* sqrt(1.0 - along.length_squared())) * upper


# The line to the hand, as long as the cosine of the upper arm's angle from it.
static func _spread(shoulder: Vector3, hand: Vector3, upper: float, lower: float) -> Vector3:
	var to: Vector3 = hand - shoulder
	var span: float = clampf(to.length(), absf(upper - lower) + 0.001, upper + lower - 0.0005)
	return to.normalized() * clampf(
			(upper * upper + span * span - lower * lower) / (2.0 * upper * span), -1.0, 1.0)


## The trunk's bones as posed, for depth(), and where the head is: taken once for
## many points, and again only when the body has moved.
func posed(rig: Rig) -> Array:
	var now: Array = [rig, rig.at("Head"), rig.turned("Head"), slices.size()]
	for name: String in BONES:
		now.append_array([rig.at(name), rig.turned(name)])
	if now == _posed_for:
		return _posed
	_posed_for = now
	var result: Array = []
	for name: String in BONES:
		var rest: Vector3 = rig.rest(name)
		var back: Basis = rig.turned(name).inverse()
		result.append([Transform3D(back, rest - back * rig.at(name)), [], rest.y, 0.0])
	# Which bone carries which slice never changes: it is worked out once.
	if _carried.is_empty() or _count != slices.size():
		_count = slices.size()
		_carried = [[], [], [], []]
		for slice: Array in slices:
			var bone: int = 0
			for i: int in BONES.size():
				if result[i][2] <= float(slice[0]) + SLICE * 0.5:
					bone = i
			(_carried[bone] as Array).append(slice)
	for i: int in BONES.size():
		result[i][1] = _carried[i]
		# Farther than this from the bone's middle line, nothing is inside its slices.
		for slice: Array in _carried[i]:
			result[i][3] = maxf(result[i][3], absf(float(slice[1]))
					+ maxf(float(slice[2]), float(slice[3])) + ARM)
	if radius > 0.0:
		_skull_at = rig.at("Head") + rig.turned("Head") * skull
	_posed = result
	return result


## How deep in meters a point of an arm is inside the trunk.
func depth(trunk: Array, point: Vector3) -> float:
	asked_of += 1
	var deepest: float = 0.0
	for bone: Array in trunk:
		if (bone[1] as Array).is_empty():
			continue
		var local: Vector3 = (bone[0] as Transform3D) * point
		if Vector2(local.x, local.z).length_squared() > float(bone[3]) * float(bone[3]):
			continue
		for slice: Array in bone[1]:
			if local.y < float(slice[0]) or local.y >= float(slice[0]) + SLICE:
				continue
			var flat := Vector2(local.x - float(slice[1]), local.z)
			var across := Vector2(float(slice[2]) + ARM, float(slice[3]) + ARM)
			var reach: float = (flat / across).length()
			if reach >= 1.0:
				continue
			# By the middle the way out is the slice's own half width.
			deepest = maxf(deepest, flat.length() * (1.0 / reach - 1.0) if reach > 0.05
					else minf(across.x, across.y) * (1.0 - reach))
	return deepest


## How deep a point of an arm is in the head.
func in_head(point: Vector3) -> float:
	return maxf(radius + ARM - point.distance_to(_skull_at), 0.0) if radius > 0.0 else 0.0


## How deep in the head the upper arm, elbow, forearm and hand are, as of the
## last posed(). The forearm is looked at as far along from the elbow as asked.
func headed(shoulder: Vector3, elbow: Vector3, hand: Vector3, along: float = 1.0) -> float:
	var deepest: float = 0.0
	for share: float in [0.6, 1.0]:
		deepest = maxf(deepest, in_head(shoulder.lerp(elbow, share)))
	for share: float in [0.25, 0.5, 0.75, 1.0]:
		if share > along:
			break
		deepest = maxf(deepest, in_head(elbow.lerp(hand, share)))
	return deepest


## How deep the elbow and forearm are in the trunk.
func inside(trunk: Array, elbow: Vector3, hand: Vector3) -> float:
	var deepest: float = 0.0
	for share: float in ALONG:
		deepest = maxf(deepest, depth(trunk, elbow.lerp(hand, share)))
	return deepest


## The first angle outward from the asked one, both from the usual, that keeps the
## arm out of the trunk and head, or the furthest out where none does: outward
## only, so that the elbow never crosses from one side of the arm to the other
## between two poses. The forearm near the hand is left to the hand's own place.
func cleared(trunk: Array, shoulder: Vector3, hand: Vector3, chest: Basis, side: float,
		asked: float, upper: float, lower: float) -> float:
	# A frame places an arm several times over, mostly in the same spot.
	var last: Array = _said[0 if side < 0.0 else 1]
	if not last.is_empty() and is_same(last[0], trunk) and last[1] == shoulder and last[2] == hand \
			and last[3] == chest and last[4] == asked:
		return last[5]
	var found: float = _outward(trunk, shoulder, hand, chest, side, asked, upper, lower,
			asked if last.is_empty() else float(last[5]))
	_said[0 if side < 0.0 else 1] = [trunk, shoulder, hand, chest, asked, found]
	return found


func _outward(trunk: Array, shoulder: Vector3, hand: Vector3, chest: Basis, side: float,
		asked: float, upper: float, lower: float, before: float) -> float:
	# elbow_at(), with what stays the same for every angle worked out once.
	var arm: Array = span(shoulder, hand, chest, side)
	var along: Vector3 = _spread(shoulder, hand, upper, lower)
	var off: float = sqrt(1.0 - along.length_squared())
	var at := func(angle_at: float) -> float:
		var elbow: Vector3 = shoulder + (along + toward(arm, angle_at) * off) * upper
		return maxf(maxf(depth(trunk, elbow), depth(trunk, elbow.lerp(hand, 0.35))),
				headed(shoulder, elbow, hand, 0.5))
	var far: float = rad_to_deg(float(arm[3]) - float(arm[4]))
	# An angle asked below the least stands at the least: the look starts there.
	var from: float = maxf(asked, rad_to_deg(float(arm[2]) - float(arm[4])))
	var now: float = at.call(asked)
	if now <= 0.0 or asked >= far:
		return asked
	# The last answer, where it is still about the first way out.
	if before > from and before <= far and at.call(before) <= 0.0 \
			and at.call(maxf(before - STICKS, from)) > 0.0:
		return before
	# Where no angle is likely to do, three looks say so.
	var last: float = at.call(far)
	if last > 0.0 and at.call((from + far) * 0.5) > 0.0:
		return far
	var was: float = from
	while was < far:
		var next: float = minf(was + 10.0, far)
		if at.call(next) <= 0.0:
			# Closed in on, so that the elbow moves smoothly as the pose does.
			for i: int in 6:
				var middle: float = (was + next) * 0.5
				if at.call(middle) <= 0.0:
					next = middle
				else:
					was = middle
			return next
		was = next
	return far


## Takes the model's own trunk and head.
func measure(rig: Rig) -> void:
	slices = BodyShape.trunk_of(rig)
	var head: Array = BodyShape.head_of(rig)
	skull = head[0]
	radius = head[1]
	# Nothing answered for the body before this one holds.
	_carried = []
	forget()


## Drops what is kept from earlier poses, as after a rewind or a new round.
func forget() -> void:
	_posed_for = []
	_said = [[], []]


static func _square(vector: Vector3, to: Vector3) -> Vector3:
	return vector - to * vector.dot(to)
