# What his arms may do on the way to the staff: the elbow kept where a living
# one could be, the front arm all but straight in a thrust, and a wrist eased
# that would be bent too far.
extends "res://view/model/retarget.gd"

const ElbowRange := preload("res://view/model/elbow_range.gd")

## How bent the front arm is in a thrust, in radians.
const FRONT_BEND: float = PI / 9.0
## How far an elbow may leave its range away from a blow, in meters (15 degrees
## of the upper arm), and the wrist it gives way to spare, in radians.
const GIVE: float = 0.073
## How far the staff may lie slantwise in a fist, and the wrist that brings it to.
const TILT: float = PI * 28.0 / 180.0
const TILT_KEPT: float = PI * 20.0 / 180.0
const EASY: float = PI * 68.0 / 180.0
const WRIST: float = PI * 75.0 / 180.0
## The most an elbow turns about its arm in a tick, in radians.
const ELBOW_TICK: float = PI * 0.85
## The most the chest turns to bring the left shoulder to its hand, in radians,
## and how short the arm is, in meters, when it turns that far.
const REACH_TURN: float = 0.6
const REACH_FULL: float = 0.12
## The carrying arm is short by this much when the whole lean is on.
const LEAN_FULL: float = 0.04
## Toppled and laid on the floor: the rest on top was fitted to the hands as
## they are without these rules.
var resting: bool = false
var _gripped: bool = false
var _passed: float = 1.0
## The arms are where a plan has them: no rule holds them to the pose before.
var _planned: bool = false
## A planned strike whose elbows the range still has a say in.
var _ranged: bool = false
## What the attack asks of the arms, as MonkeyStaff.phase has it.
var _blow := Vector2.ZERO
## Per arm: the way its elbow went last and this time, as the chest has it.
var _went: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _goes: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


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
			* clampf((PI - absf(angle)) / REACH_TURN, 0.0, 1.0) * (1.0 - arms.firm)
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
	var much: float = clampf(short / LEAN_FULL, 0.0, 1.0) * (1.0 - arms.firm)
	return _chest(joints, Basis(Quaternion.IDENTITY.slerp(more, much)) * trunk)


# As arms.place, with the elbow kept where an elbow can be, judged from where
# the shoulder and the wrist came to.
func _place(i: int, palm: Vector3, hand: Basis, trunk: Basis, toward: Vector3) -> Vector3:
	var side: String = "Left" if i == 0 else "Right"
	if resting:
		return arms.place(i, palm, hand, trunk, 0.0, toward)
	# A plan's way is where the elbow came to after every rule: taken as it is.
	if _planned and not _ranged:
		_goes[i] = trunk.inverse() * toward
		return arms.place(i, palm, hand, trunk, 0.0, toward)
	arms.place(i, palm, hand, trunk, 0.0, toward)
	var kept: Vector3 = ElbowRange.pole(rig.at(side + "UpperArm"), rig.at(side + "Hand"), trunk,
			-1.0 if i == 0 else 1.0, toward, _upper(side), _lower(side))
	if _planned:
		_goes[i] = trunk.inverse() * kept
		return arms.place(i, palm, hand, trunk, 0.0, kept)
	return arms.place(i, palm, hand, trunk, 0.0, _steady(i, _led(i, kept), trunk))


# way, turned toward the elbow's own path where a strike gives it one.
func _led(_i: int, way: Vector3) -> Vector3:
	return way


# The nearest way into the range can change sides at once; the elbow does not.
# The way it goes is turned about the arm's line only so far in a tick.
func _steady(i: int, asked: Vector3, trunk: Basis) -> Vector3:
	var side: String = "Left" if i == 0 else "Right"
	var line: Vector3 = (rig.at(side + "Hand") - rig.at(side + "UpperArm")).normalized()
	var way: Vector3 = asked - line * asked.dot(line)
	if way.length_squared() < 1e-8:
		return asked
	way = way.normalized()
	if _gripped and not _planned:
		var was: Vector3 = trunk * _went[i]
		was -= line * was.dot(line)
		# An arm come round to where its elbow was has nothing to go on.
		if was.length() > 0.2:
			var turn: float = was.signed_angle_to(way, line)
			var most: float = _most_round() * _passed
			if absf(turn) > most:
				way = was.normalized().rotated(line, signf(turn) * most)
	_goes[i] = trunk.inverse() * way
	return way


# In a thrust the front hand goes to where on the staff its arm is all but
# straight, found by trying: the shoulder rises and reaches as the arm does.
func _straighten(middle: Vector3, along: Vector3, on: float, hand: Basis, trunk: Basis,
		bent: Vector3, least: float, most: float) -> Vector3:
	var upper: float = _upper("Left")
	var lower: float = _lower("Left")
	var span: float = sqrt(upper * upper + lower * lower + 2.0 * upper * lower * cos(FRONT_BEND))
	var at: float = on
	var got: Vector3 = _place(0, middle + along * at, hand, trunk, bent)
	for attempt: int in 4:
		var arm: Vector3 = rig.at("LeftHand") - rig.at("LeftUpperArm")
		var more: float = (span - arm.length()) / maxf(along.dot(arm.normalized()), 0.4)
		at = clampf(at + more, least, most)
		got = _place(0, middle + along * at, hand, trunk, bent)
	# Solved where the arm would be straight, and only then blended toward it.
	if _blow.x < 1.0:
		got = _place(0, middle + along * lerpf(on, at, _blow.x), hand, trunk, bent)
	return got


# Whether the strike holds its fists to the staff.
func arm_plan_kept() -> bool:
	return false


# A wrist bent far is first eased by the staff lying a little slantwise in the
# fist, the palm where it was.
func _slant(i: int, palm: Vector3, hand: Basis, trunk: Basis) -> Basis:
	var side: String = "Left" if i == 0 else "Right"
	var knuckles: Vector3 = Rig.QUARTER.inverse() \
			* (rig.rest(side + "MiddleProximal") - rig.rest(side + "Hand")).normalized()
	var turned: Basis = hand
	var by: float = 0.0
	for attempt: int in 3:
		var forearm: Vector3 = rig.at(side + "Hand") - rig.at(side + "LowerArm")
		var axis: Vector3 = (turned * knuckles).cross(forearm)
		var more: float = minf((turned * knuckles).angle_to(forearm) - EASY,
				(TILT_KEPT if arm_plan_kept() else TILT) - by)
		if more <= 0.001 or axis.length_squared() < 1e-8:
			break
		turned = Basis(axis.normalized(), more) * turned
		by += more
		_place(i, palm, turned, trunk, trunk * _goes[i])
	return turned


# Away from a blow a wrist bent too far is eased by turning the elbow about the
# arm's line, no further out of its range than it may go. got is where the palm
# is now.
func _spare(i: int, palm: Vector3, hand: Basis, trunk: Basis, got: Vector3) -> Vector3:
	var side: String = "Left" if i == 0 else "Right"
	var shoulder: Vector3 = rig.at(side + "UpperArm")
	var wrist: Vector3 = rig.at(side + "Hand")
	var knuckles: Vector3 = hand * (Rig.QUARTER.inverse()
			* (rig.rest(side + "MiddleProximal") - rig.rest(side + "Hand"))).normalized()
	var line: Vector3 = (wrist - shoulder).normalized()
	var middle: Vector3 = shoulder + line * (rig.at(side + "LowerArm") - shoulder).dot(line)
	var off: Vector3 = rig.at(side + "LowerArm") - middle
	var bend: float = (wrist - middle - off).angle_to(knuckles)
	if bend <= WRIST:
		return got
	var best: float = 0.0
	var least: float = bend
	var side_of: float = -1.0 if i == 0 else 1.0
	var limit: float = maxf(GIVE * _blow.y, 0.005)
	var here: float = _beyond(shoulder, middle + off, wrist, trunk, side_of)
	for sign_of: float in [1.0, -1.0]:
		var last: float = here
		for step: int in range(1, 17):
			var turn: float = sign_of * step * 0.1
			var elbow: Vector3 = middle + off.rotated(line, turn)
			var out: float = _beyond(shoulder, elbow, wrist, trunk, side_of)
			# An elbow that starts outside its range may still be turned into it.
			if out > limit:
				if out >= last:
					break
				last = out
				continue
			last = out
			var now: float = (wrist - elbow).angle_to(knuckles)
			# The least turn that brings it within, and else the one nearest to it.
			var better: bool = now <= WRIST and (least > WRIST or absf(turn) < absf(best))
			if better or (now > WRIST and least > WRIST and now < least):
				least = now
				best = turn
			if now <= WRIST:
				break
	if best == 0.0:
		return got
	return arms.place(i, palm, hand, trunk, 0.0, _steady(i, off.rotated(line, best * (1.0 - _bound())), trunk))


# How far an elbow may turn about its arm in a tick.
func _most_round() -> float:
	return ELBOW_TICK


# How far a strike holds the elbows to their paths.
func _bound() -> float:
	return 0.0


static func _beyond(shoulder: Vector3, elbow: Vector3, wrist: Vector3, trunk: Basis,
		side: float) -> float:
	var over: Vector3 = ElbowRange.outside(shoulder, elbow, wrist, trunk, side)
	return maxf(over.x, maxf(over.y, over.z))


func _upper(side: String) -> float:
	return rig.rest(side + "UpperArm").distance_to(rig.rest(side + "LowerArm"))


func _lower(side: String) -> float:
	return rig.rest(side + "LowerArm").distance_to(rig.rest(side + "Hand"))
