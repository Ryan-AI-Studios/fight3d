# His two hands on the staff: each palm on it where the stand-in's is, turned so
# that the wrist bends least, the chest turning after a hand that falls short.
extends "res://view/monkey/model_arm_rules.gd"

const ArmPlan := preload("res://view/monkey/arm_plan.gd")

## The palm keeps this far inside the ends.
const INSIDE: float = 0.06
## The most a hand turns about the staff in a tick, in radians.
const HAND_TICK: float = PI / 3.0
## Ways the elbow may swing from the stand-in's to spare the wrist, in radians.
const SWINGS: Array[float] = [0.0, -0.5, 0.5, -1.0, 1.0]
## The turns about the staff the search tries, in 24ths, nearest the last first.
const NEAR: Array[int] = [0, 1, 23, 2, 22, 3, 21, 4, 20, 5, 19, 6, 18, 7, 17, 8, 16, 9, 15,
		10, 14, 11, 13, 12]
## The free hand and both elbows stay this far above the floor.
const HAND_FLOOR: float = 0.06

## The most an arm bone rolls about itself in a tick of a strike that gives its
## elbows a path, in radians. An arm folded on itself would roll right over.
const ROLL_TICK: float = PI * 0.19

## Where the staff is, for the mesh: its own +Y is the end behind the right hand.
var staff := Transform3D.IDENTITY
var arm_plan := ArmPlan.new()

var _held_left: Basis
## Per hand: the socket's orientation and which way the thumb runs along the staff.
var _turned: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var _thumb: Array[float] = [1.0, 1.0]
var _swung: Array[float] = [0.0, 0.0]
var _rested: bool = false
## Per arm the way a strike asks its elbow to go, and by how much.
var _guide: Array = []
var _guided: float = 0.0
var _round: float = ELBOW_TICK
## Per arm bone, how it was turned last and the way it ran.
var _rolled: Dictionary = {}


func _hands(joints: Dictionary, floor_at: float) -> void:
	# Toppled, the hands owe nothing to how they came there, and the first pose up
	# from it owes nothing to them.
	if resting or _rested:
		_gripped = false
	_rested = resting
	_blow = joints.get("blow", Vector2.ZERO)
	_guide = joints.get("elbow_ways", [])
	_guided = joints.get("elbow_much", 0.0)
	_round = joints.get("elbow_round", ELBOW_TICK)
	var placed: Transform3D = joints.staff
	var along: Vector3 = placed.basis.x.normalized()
	var grips: Vector2 = joints.grips
	var free: float = joints.get("free", 0.0)
	var half: float = (joints.tip as float) + grips.x
	var far: Vector3 = placed.origin + along * grips.y
	far = far.lerp(joints.off_hand, free)
	var trunk: Basis = _turn_to_reach(joints, far, rig.turned("UpperChest"))
	_planned = arm_plan.holds() and free <= 0.0 and not resting
	if _planned:
		# Its shoulders rise as far as they are asked, at once.
		arms._may = INF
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
		var plan: Array = arm_plan.hand(i, trunk) if _planned else []
		if not _planned and not resting:
			pole = ElbowRange.pole(rig.at(side + "UpperArm"), palm - _turned[i] * socket, trunk,
					-1.0 if i == 0 else 1.0, pole, _upper(side), _lower(side))
		var hand: Basis = Basis.IDENTITY
		if not _planned:
			pole = _led(i, pole)
			hand = _orient(i, palm, pole, trunk)
		if i == 1:
			trunk = _lean_to(joints, palm, trunk)
		var bent: Vector3 = pole
		if _planned:
			plan = arm_plan.hand(i, trunk)
			hand = plan[0]
			bent = plan[1]
			palm = placed.origin + along * float(plan[2])
			on = plan[2]
			_follow(i, hand)
		else:
			bent = _swing_of(pole, (palm - rig.at(side + "UpperArm")).normalized(),
					_swung[i] * (1.0 - _guided))
			# The right elbow comes round where a pose asks, so that its forearm
			# shows from the side the camera is on.
			var round_by: float = joints.get("elbow_turn", 0.0)
			if i == 1 and round_by != 0.0:
				bent = _swing_of(bent, (palm - rig.at(side + "UpperArm")).normalized(), round_by)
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
		if under <= 0.0 and not resting and not _planned and not (i == 0 and free > 0.0):
			hand = _slant(i, palm, hand, trunk)
			got = rig.at(side + "Hand") + rig.turned(side + "Hand") * (rig.rest("Weapon" + side.left(1))
					- rig.rest(side + "Hand"))
			if i == 0 and _blow.x > 0.0:
				# The hand's slant and its place on the staff each move the other.
				var upright: Basis = _turned[0]
				for pass_of: int in 2:
					palm = _straighten(placed.origin, along, on, hand, trunk, bent, grips.x + 0.2,
							half - INSIDE)
					hand = _slant(0, palm, upright, trunk)
				got = palm
			got = _spare(i, palm, hand, trunk, got)
		if i == 1:
			grip = got
		arm_plan.chest = trunk.get_rotation_quaternion()
		arm_plan.shown[i] = [trunk.get_rotation_quaternion().inverse() * hand.get_rotation_quaternion(),
				_goes[i], (got - placed.origin).dot(along)]
	for side: String in ["Left", "Right"]:
		_unrolled(side + "UpperArm", side + "LowerArm", [side + "LowerArm", side + "Hand"])
		_unrolled(side + "LowerArm", side + "Hand", [side + "Hand"])
	_gripped = true
	_went.assign(_goes)
	point = placed.origin + along * half
	missing = 0.0
	arms.close("Right", 1.0)
	arms.close("Left", 1.0 - 0.75 * free)


func _led(i: int, way: Vector3) -> Vector3:
	if _planned or _guided <= 0.0 or _guide.is_empty():
		return way
	return way.normalized().slerp(_guide[i], _guided)


func arm_plan_kept() -> bool:
	return arm_plan.kept


func _most_round() -> float:
	return _round


func _bound() -> float:
	return _guided


# Holds a bone's roll near last tick's: the joints below stay where they are.
func _unrolled(bone: String, next: String, below: Array) -> void:
	var line: Vector3 = (rig.at(next) - rig.at(bone)).normalized()
	var now: Quaternion = rig.turned(bone).get_rotation_quaternion()
	if _gripped and not _guide.is_empty() and _rolled.has(bone):
		var expected: Quaternion = Quaternion(_rolled[bone][1], line) * (_rolled[bone][0] as Quaternion)
		var off: Quaternion = now * expected.inverse()
		var roll: float = wrapf(2.0 * atan2(Vector3(off.x, off.y, off.z).dot(line), off.w), -PI, PI)
		var most: float = ROLL_TICK * _passed
		if absf(roll) > most:
			var kept: Array[Basis] = []
			for name: String in below:
				kept.append(rig.turned(name))
			now = Quaternion(line, signf(roll) * most) * expected
			rig.turn(bone, Basis(now))
			for i: int in below.size():
				rig.turn(below[i], kept[i])
	_rolled[bone] = [now, line]


# What a planned hand leaves for the poses after the plan.
func _follow(i: int, hand: Basis) -> void:
	_turned[i] = hand.orthonormalized()
	var held_by: Basis = _held_left if i == 0 else held
	_thumb[i] = 1.0 if (hand * held_by.y).dot(staff.basis.y) >= 0.0 else -1.0
	_swung[i] = 0.0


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
	var first: int = 0
	# The thumb and turn of last tick first: a good answer found early lets most of
	# the others be dropped unworked, as no part of a cost is below nothing. Ties
	# go as they would in the order thumb, turn, swing.
	# A hand arm_plan.gd holds to the guard's grip keeps its thumb that way.
	var both: Array = [_thumb[i]] if arm_plan.kept and _gripped else [_thumb[i], -_thumb[i]]
	for thumb: float in ([1.0] if i in arm_plan.guard_hands else both):
		var thumbed: float = 0.0 if thumb > 0.0 else 12.0
		if thumbed > least:
			continue
		# Carried on from the last turn, so that it follows a spinning staff.
		var base := staff.basis * (Basis.IDENTITY if thumb > 0.0 else Basis(Vector3.RIGHT, PI)) \
				* held_by.inverse()
		# Carried on from the last turn, so that it follows a spinning staff.
		if _gripped and thumb == _thumb[i]:
			var now: Vector3 = (was * held_by.y).normalized()
			if now.dot(axis * thumb) > -0.9:
				base = Basis(Quaternion(now, axis * thumb)) * was
		for k: int in NEAR:
			var hand: Basis = Basis(axis, TAU * k / 24.0) * base
			var turn: float = 0.0
			if _gripped:
				turn = rad_to_deg(was.get_rotation_quaternion().angle_to(hand.get_rotation_quaternion())) * 0.4
			if thumbed + turn > least:
				continue
			var reach: Vector3 = palm - hand * socket - shoulder
			var span: float = clampf(reach.length(), absf(upper - lower) + 0.001, upper + lower - 0.0005)
			var line: Vector3 = reach.normalized()
			var angle: float = acos(clampf(
					(upper * upper + span * span - lower * lower) / (2.0 * upper * span), -1.0, 1.0))
			for s: int in SWINGS.size():
				var swing: float = SWINGS[s]
				# Added in the order of the whole cost, so that rounding cannot differ.
				if thumbed + absf(swing) * 40.0 + absf(swing - _swung[i]) * 20.0 + turn > least:
					continue
				var elbow: Vector3 = (line * cos(angle) + _swing_of(pole, line, swing) * sin(angle)) * upper
				var bent: float = rad_to_deg((line * span - elbow).angle_to(hand * knuckles))
				var cost: float = bent * 0.3 + maxf(bent - 50.0, 0.0) * 3.0 + maxf(bent - 70.0, 0.0) * 20.0 \
						+ maxf(reach.length() - upper - lower, 0.0) * 500.0 + thumbed \
						+ absf(swing) * 40.0 + absf(swing - _swung[i]) * 20.0 + turn
				if cost > least:
					continue
				# An elbow that would have to be moved is no way to spare a wrist.
				var over: Vector3 = ElbowRange.outside(shoulder, shoulder + elbow, shoulder + reach,
						trunk, sign_of)
				cost += maxf(over.x + over.y + over.z - GIVE * _blow.y, 0.0) * 1000.0
				var place: int = (0 if thumb > 0.0 else 120) + k * 5 + s
				if cost < least or (cost == least and place < first):
					least = cost
					first = place
					best = hand
					way = thumb
					swung = swing
	if _gripped:
		var from: Quaternion = was.get_rotation_quaternion()
		var to: Quaternion = best.get_rotation_quaternion()
		var turn: float = from.angle_to(to)
		var most: float = (arm_plan.slow if i == 0 and arm_plan.slow < INF else HAND_TICK) * _passed
		if arm_plan.kept or (i == 0 and arm_plan.slow < INF):
			# Measured from the hand carried round with the staff, so the swing is free.
			var carried: Basis = Basis(Quaternion((was * held_by.y).normalized(), axis * way)) * was
			var past: float = carried.get_rotation_quaternion().angle_to(best.get_rotation_quaternion())
			if i == 0 and arm_plan.slow < INF:
				most = arm_plan.slow * _passed
			if past > most:
				best = carried.slerp(best.orthonormalized(), most / past)
		else:
			best = Basis(from.slerp(best.get_rotation_quaternion(), 1.0 if turn <= most else most / turn))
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
