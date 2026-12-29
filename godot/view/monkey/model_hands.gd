# His two hands on the staff: each palm on it where the stand-in's is, turned so
# that the wrist bends least, the chest turning after a hand that falls short.
extends "res://view/model/retarget.gd"

const ElbowRange := preload("res://view/model/elbow_range.gd")

## The palm keeps this far inside the ends.
const INSIDE: float = 0.06
## The most a hand turns about the staff in a tick, in radians.
const HAND_TICK: float = PI / 3.0
## Ways the elbow may swing from the stand-in's to spare the wrist, in radians.
const SWINGS: Array[float] = [0.0, -0.5, 0.5, -1.0, 1.0]
## The most an elbow turns about its arm in a tick, in radians.
const ELBOW_TICK: float = PI * 0.75
## The free hand and both elbows stay this far above the floor.
const HAND_FLOOR: float = 0.06
## The most the chest turns to bring the left shoulder to its hand, in radians,
## and how short the arm is, in meters, when it turns that far.
const REACH_TURN: float = 0.6
const REACH_FULL: float = 0.12
## The carrying arm is short by this much when the whole lean is on.
const LEAN_FULL: float = 0.04

## Where the staff is, for the mesh: its own +Y is the end behind the right hand.
var staff := Transform3D.IDENTITY

var _held_left: Basis
## Per hand: the socket's orientation and which way the thumb runs along the staff.
var _turned: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var _thumb: Array[float] = [1.0, 1.0]
var _gripped: bool = false
## Per arm: the way its elbow went last and this time, as the chest has it.
var _went: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _goes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _swung: Array[float] = [0.0, 0.0]
var _passed: float = 1.0


func _hands(joints: Dictionary, floor_at: float) -> void:
	var placed: Transform3D = joints.staff
	var along: Vector3 = placed.basis.x.normalized()
	var grips: Vector2 = joints.grips
	var free: float = joints.get("free", 0.0)
	var half: float = (joints.tip as float) + grips.x
	var far: Vector3 = placed.origin + along * grips.y
	far = far.lerp(joints.off_hand, free)
	var trunk: Basis = _turn_to_reach(joints, far, rig.turned("UpperChest"))
	# Right first: the staff is carried in it.
	for i: int in [1, 0]:
		var side: String = "Left" if i == 0 else "Right"
		var shown: Vector3 = joints.off_hand if i == 0 else (joints.sword as Transform3D).origin
		if i == 0 and free > 0.0:
			shown.y = maxf(shown.y, floor_at + HAND_FLOOR)
		# The stand-in's elbow as it bends off its own shoulder and hand.
		var pole: Vector3 = (joints.elbows[i] as Vector3) - ((joints.shoulders[i] as Vector3) + shown) * 0.5 \
				+ trunk * (Arms.POLE_LEFT if i == 0 else Arms.POLE_RIGHT) * 0.05
		# On the staff where the stand-in's hand is, or nearest to it.
		var on: float = grips.x if i == 1 else clampf((shown - placed.origin).dot(along),
				-half + INSIDE, half - INSIDE)
		var palm: Vector3 = placed.origin + along * on
		# The hand is turned about an elbow already where one can be, or the wrist
		# would be eased for an elbow that then moves.
		rig.turn(side + "Shoulder", trunk)
		var socket: Vector3 = Rig.QUARTER.inverse() * (rig.rest("Weapon" + side.left(1)) - rig.rest(side + "Hand"))
		pole = ElbowRange.pole(rig.at(side + "UpperArm"), palm - _turned[i] * socket, trunk,
				-1.0 if i == 0 else 1.0, pole, _upper(side), _lower(side))
		var hand: Basis = _orient(i, palm, pole, trunk)
		if i == 1:
			trunk = _lean_to(joints, palm, trunk)
		var bent: Vector3 = _swing_of(pole, (palm - rig.at(side + "UpperArm")).normalized(), _swung[i])
		if i == 0 and free > 0.0:
			# The free hand goes where the stand-in's claw is, and hangs off its arm.
			palm = palm.lerp(shown, free)
			bent = bent.lerp(pole, free)
			_place(0, palm, Basis.IDENTITY, trunk, bent)
			hand = hand.slerp(rig.turned("LeftHand") * Rig.QUARTER, free)
		var got: Vector3 = _place(i, palm, hand, trunk, bent)
		# An elbow that would go under the floor bends upward, a free hand with it.
		var under: float = floor_at + HAND_FLOOR - rig.at(side + "LowerArm").y
		if under > 0.0:
			var up: Vector3 = Vector3.UP * under
			bent += up * 8.0
			got = arms.place(i, palm + (up if i == 0 and free > 0.0 else Vector3.ZERO), hand, trunk, 0.0,
					bent)
		# Short of its place, the hand slides along the staff rather than let go.
		for attempt: int in 3:
			if (i == 0 and free > 0.0) or got.distance_to(palm) < 0.01:
				break
			on = clampf((got - placed.origin).dot(along), -half + INSIDE, half - INSIDE)
			palm = placed.origin + along * on
			got = arms.place(i, palm, hand, trunk, 0.0, bent) if under > 0.0 \
					else _place(i, palm, hand, trunk, bent)
		if i == 1:
			grip = got
	_gripped = true
	_went.assign(_goes)
	point = placed.origin + along * half
	missing = 0.0
	arms.close("Right", 1.0)
	arms.close("Left", 1.0 - 0.75 * free)


# As arms.place, with the elbow kept where an elbow can be, judged from where
# the shoulder and the wrist came to.
func _place(i: int, palm: Vector3, hand: Basis, trunk: Basis, toward: Vector3) -> Vector3:
	var side: String = "Left" if i == 0 else "Right"
	arms.place(i, palm, hand, trunk, 0.0, toward)
	var kept: Vector3 = ElbowRange.pole(rig.at(side + "UpperArm"), rig.at(side + "Hand"), trunk,
			-1.0 if i == 0 else 1.0, toward, _upper(side), _lower(side))
	# The nearest way into the range can change sides at once; the elbow does not.
	var way: Vector3 = trunk.inverse() * kept.normalized()
	if _gripped and _went[i] != Vector3.ZERO:
		var turn: float = _went[i].angle_to(way)
		var most: float = ELBOW_TICK * _passed
		if turn > most:
			way = _went[i].slerp(way, most / turn)
	_goes[i] = way
	return arms.place(i, palm, hand, trunk, 0.0, trunk * way)


func _upper(side: String) -> float:
	return rig.rest(side + "UpperArm").distance_to(rig.rest(side + "LowerArm"))


func _lower(side: String) -> float:
	return rig.rest(side + "LowerArm").distance_to(rig.rest(side + "Hand"))


# Turns the chest toward the left hand's place when its arm would fall short, the
# narrower shoulders being further from it than the stand-in's.
func _turn_to_reach(joints: Dictionary, palm: Vector3, trunk: Basis) -> Basis:
	rig.turn("LeftShoulder", trunk)
	var shoulder: Vector3 = rig.at("LeftUpperArm")
	var short: float = shoulder.distance_to(palm) - Reach.arm(rig, "Left")
	if short <= 0.0:
		return trunk
	var middle: Vector3 = rig.at("UpperChest")
	var now: Vector3 = shoulder - middle
	var toward: Vector3 = palm - middle
	var angle: float = Vector2(now.x, -now.z).angle_to(Vector2(toward.x, -toward.z))
	# Fading out toward straight behind, where the way round would change sides.
	var by: float = clampf(angle, -REACH_TURN, REACH_TURN) * clampf(short / REACH_FULL, 0.0, 1.0) \
			* clampf((PI - absf(angle)) / REACH_TURN, 0.0, 1.0)
	return _chest(joints, Basis(Vector3.UP, by) * trunk)


# Turns the chest, with the head left looking where it did. Curled into a ball
# the neck stays curled too.
func _chest(joints: Dictionary, trunk: Basis) -> Basis:
	var neck: Quaternion = rig.turned("Neck").get_rotation_quaternion()
	var head: Basis = rig.turned("Head")
	rig.turn("UpperChest", trunk)
	var between: Quaternion = rig.turned("UpperChest").get_rotation_quaternion().slerp(
			head.get_rotation_quaternion(), 0.5)
	rig.turn("Neck", Basis(between.slerp(neck, minf(float(joints.get("tuck", 0.0)) * 4.0, 1.0))))
	rig.turn("Head", head)
	return rig.turned("UpperChest")


# Turns the chest after the carrying hand when the arm alone falls short. The
# wrist is taken to lie short of the palm toward the shoulder: the hand's own
# turn changes in steps, and the head would jump with it.
func _lean_to(joints: Dictionary, palm: Vector3, trunk: Basis) -> Basis:
	rig.turn("RightShoulder", trunk)
	var wrist: Vector3 = palm + (rig.at("RightUpperArm") - palm).normalized() \
			* rig.rest("WeaponR").distance_to(rig.rest("RightHand"))
	# The whole turn comes on with the first hair short, so it is eased in here.
	var short: float = rig.at("RightUpperArm").distance_to(wrist) - Reach.arm(rig, "Right") * 0.985
	if short <= 0.0:
		return trunk
	var more: Quaternion = Reach.lean(rig, wrist).get_rotation_quaternion()
	var much: float = clampf(short / LEAN_FULL, 0.0, 1.0)
	return _chest(joints, Basis(Quaternion.IDENTITY.slerp(more, much)) * trunk)


# The turn of a hand round the staff: the thumb one way or the other, and about
# the staff so that the wrist bends least, moving only so fast.
func _orient(i: int, palm: Vector3, pole: Vector3, trunk: Basis) -> Basis:
	var side: String = "Left" if i == 0 else "Right"
	var held_by: Basis = _held_left if i == 0 else held
	var axis: Vector3 = staff.basis.y.normalized()
	var socket: Vector3 = Rig.QUARTER.inverse() * (rig.rest("Weapon" + side.left(1)) - rig.rest(side + "Hand"))
	var knuckles: Vector3 = Rig.QUARTER.inverse() \
			* (rig.rest(side + "MiddleProximal") - rig.rest(side + "Hand")).normalized()
	var was: Basis = _turned[i]
	rig.turn(side + "Shoulder", trunk)
	var shoulder: Vector3 = rig.at(side + "UpperArm")
	var upper: float = _upper(side)
	var lower: float = _lower(side)
	var sign_of: float = -1.0 if i == 0 else 1.0
	var best: Basis = was
	var swung: float = _swung[i]
	var way: float = _thumb[i]
	var least: float = INF
	for thumb: float in [1.0, -1.0]:
		var base := staff.basis * (Basis.IDENTITY if thumb > 0.0 else Basis(Vector3.RIGHT, PI)) \
				* held_by.inverse()
		# Carried on from the last turn, so that it follows a spinning staff.
		if _gripped and thumb == _thumb[i]:
			var now: Vector3 = (was * held_by.y).normalized()
			if now.dot(axis * thumb) > -0.9:
				base = Basis(Quaternion(now, axis * thumb)) * was
		for k: int in 24:
			var hand: Basis = Basis(axis, TAU * k / 24.0) * base
			var reach: Vector3 = palm - hand * socket - shoulder
			var span: float = clampf(reach.length(), absf(upper - lower) + 0.001, upper + lower - 0.0005)
			var line: Vector3 = reach.normalized()
			var angle: float = acos(clampf(
					(upper * upper + span * span - lower * lower) / (2.0 * upper * span), -1.0, 1.0))
			var turn: float = 0.0
			if _gripped:
				turn = rad_to_deg(was.get_rotation_quaternion().angle_to(hand.get_rotation_quaternion())) * 0.4
			for swing: float in SWINGS:
				var elbow: Vector3 = (line * cos(angle) + _swing_of(pole, line, swing) * sin(angle)) * upper
				var bent: float = rad_to_deg((line * span - elbow).angle_to(hand * knuckles))
				var cost: float = bent * 0.3 + maxf(bent - 50.0, 0.0) * 3.0 + maxf(bent - 70.0, 0.0) * 20.0 \
						+ maxf(reach.length() - upper - lower, 0.0) * 500.0 + (0.0 if thumb > 0.0 else 12.0) \
						+ absf(swing) * 40.0 + absf(swing - _swung[i]) * 20.0 + turn
				# An elbow that would have to be moved is no way to spare a wrist.
				var over: Vector3 = ElbowRange.outside(shoulder, shoulder + elbow, shoulder + reach,
						trunk, sign_of)
				cost += (over.x + over.y + over.z) * 1000.0
				if cost < least:
					least = cost
					best = hand
					way = thumb
					swung = swing
	if _gripped:
		var from: Quaternion = was.get_rotation_quaternion()
		var to: Quaternion = best.get_rotation_quaternion()
		var turn: float = from.angle_to(to)
		var most: float = HAND_TICK * _passed
		best = Basis(from.slerp(to, 1.0 if turn <= most else most / turn))
	_turned[i] = best.orthonormalized()
	_thumb[i] = way
	_swung[i] = swung if not _gripped else move_toward(_swung[i], swung, 0.35 * _passed)
	return _turned[i]


# The elbow's way square to the arm's line, swung round it.
static func _swing_of(pole: Vector3, line: Vector3, swing: float) -> Vector3:
	var square: Vector3 = pole - line * pole.dot(line)
	# An elbow asked to go along its own arm has no way of its own.
	if square.length_squared() < 1e-8:
		square = line.cross(Vector3.UP if absf(line.y) < 0.9 else Vector3.RIGHT)
	return square.normalized().rotated(line.normalized(), swing)
