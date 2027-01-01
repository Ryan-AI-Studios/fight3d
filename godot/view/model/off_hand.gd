# The hand without the sword's weight: on the end of the hilt, or clearly let go.
# It never hovers near it.
extends RefCounted

const Arms := preload("res://view/model/arms.gd")
const Rig := preload("res://view/model/rig.gd")

## Further from the hilt than this and the hand is let go.
const ON_HILT: float = Arms.ON_HILT
## Ticks it takes to let go of the hilt or take it again.
const LET_GO: float = 6.0
## Further than this from the stand-in's hilt, the stand-in's hand is elsewhere.
const ELSEWHERE: float = 0.1
## How low the elbow of a free hand may come to the floor.
const ELBOW: float = 0.06
## How near to opposite, in radians, the shoulder counts as across already: more
## than the edge rolls in the guard's first pose (0.45), and enough that a missed
## Storm Lunge is across it from the first tick of the way back.
const SEAM: float = 0.55

## Whether the hand is off the hilt, wholly or on its way.
var free: bool = false
## How far it is from the hilt while it holds, in meters.
var gap: float = 0.0
var _loose: float = 0.0
## A throwing hand this far from the hilt is all its own.
const THROWN_CLEAR: float = 0.25


## How far the fingers are open, from 0 (holding) to 1 (let go).
func loose() -> float:
	return _loose


## The stand-in's own hand is off its hilt: it is bracing or reaching.
static func reaching(joints: Dictionary) -> bool:
	var sword: Transform3D = joints.sword
	var hand: Vector3 = joints.off_hand
	var end: Vector3 = sword.origin - sword.basis.x.normalized() * 0.25
	return hand.distance_to(Geometry3D.get_closest_point_to_segment(hand, end, sword.origin)) > ELSEWHERE


## Holds the hilt unless it has to let go, and returns where the main hand is.
## main and other are the two hands' orientations on the hilt. step is how much of
## the change between holding and free this pose may make.
func pose(arms: Arms, joints: Dictionary, palm: Vector3, way: Vector3, main: Basis, other: Basis,
		behind: float, trunk: Basis, let_go: bool, may_move: bool, lying: float,
		floor_at: float, step: float, length: float, regrip: float = 0.0) -> Vector3:
	if regrip > 0.0:
		return _come_back(arms, palm, way, main, other, behind, trunk, may_move, length, regrip,
				floor_at)
	if joints.get("thrown", false):
		return _cast(arms, joints, palm, way, main, other, behind, trunk, may_move, length)
	var out: bool = reaching(joints)
	# An elbow that is striking keeps its arm folded, though the stand-in's hand is
	# back by the hilt: it would drop to the hip and come out again.
	var struck: float = joints.get("elbow_much", 0.0) if joints.get("elbow_free", false) else 0.0
	var wants_free: bool = let_go or out or struck > 0.5
	arms.aimed = way
	gap = 0.0
	# Where the main hand is: holding the hilt places its arm, and nothing before.
	var grip: Vector3
	if not wants_free or _loose < 1.0:
		grip = arms.hold(palm, way, main, other, behind, trunk, may_move, length)
		gap = arms.gap
		wants_free = wants_free or gap > ON_HILT
	else:
		grip = arms.place(1, palm, main, trunk)
	_loose = move_toward(_loose, 1.0 if wants_free else 0.0, step / LET_GO)
	free = _loose > 0.0
	if not free:
		return grip
	var chest: Basis = arms.rig.turned("UpperChest")
	var shoulder: Vector3 = arms.rig.at("LeftUpperArm")
	# The stand-in's own place for a reaching hand, out to the side on the floor,
	# or hanging by the hip.
	var rest: Vector3 = joints.off_hand if out or joints.get("elbow_free", false) \
			else shoulder + chest * Vector3(-0.06, -0.46, -0.2)
	if lying > 0.0:
		rest = rest.lerp(shoulder + chest * Vector3(0.0, -0.2, -0.5), lying)
	rest.y = maxf(rest.y, floor_at + 0.04)
	var to: Vector3 = (arms.rig.at("WeaponL") as Vector3).lerp(rest, _loose) if _loose < 1.0 else rest
	for attempt: int in 6:
		arms.place(0, to, Basis.IDENTITY, chest)
		if arms.rig.at("LeftLowerArm").y >= floor_at + ELBOW:
			break
		to.y += 0.06
	# An elbow that strikes goes where the pose leads it.
	var much: float = joints.get("elbow_much", 0.0)
	if much > 0.0 and joints.get("elbow_free", false):
		var from: Vector3 = arms.rig.at("LeftLowerArm") \
				- (arms.rig.at("LeftUpperArm") + arms.rig.at("LeftHand")) * 0.5
		var led: Vector3 = chest * (joints.elbow_ways[0] as Vector3)
		arms.place(0, to, Basis.IDENTITY, chest, 0.0, from.normalized().slerp(led.normalized(), much))
		return grip
	if lying <= 0.0:
		_out_of_trunk(arms, to, chest, floor_at)
	return grip


# A free arm in the trunk goes out to its own side of it, its palm from to.
static func _out_of_trunk(arms: Arms, to: Vector3, chest: Basis, floor_at: float) -> void:
	var deep: float = arms.sunk_arm()
	if deep <= 0.0:
		return
	# A step may go deeper before the next comes out: the best of them is kept.
	var least: float = deep
	var best: Vector3 = to
	for attempt: int in 4:
		to += chest * Vector3(0.5, 0.0, -1.0) * deep
		arms.place(0, to, Basis.IDENTITY, chest)
		deep = arms.sunk_arm()
		if deep < least and arms.rig.at("LeftLowerArm").y >= floor_at + ELBOW:
			least = deep
			best = to
		if deep <= 0.0:
			break
	arms.place(0, best, Basis.IDENTITY, chest)


# Part of the way from hanging by the hip to the hilt, chest and hands together.
func _come_back(arms: Arms, palm: Vector3, way: Vector3, main: Basis, other: Basis, behind: float,
		trunk: Basis, may_move: bool, length: float, regrip: float, floor_at: float) -> Vector3:
	var grip: Vector3 = arms.hold(palm, way, main, other, behind, trunk, may_move, length)
	var over: bool = _across(arms, grip - arms.aimed * behind, other)
	var hilt: Vector3 = arms.rig.at("WeaponL")
	# All the way back, the hand is the very one that holds, on the guard's side.
	if regrip >= 1.0:
		if over:
			arms.place(0, grip - arms.aimed * behind, Basis(arms.aimed, Arms.ROUND) * other,
					arms.rig.turned("UpperChest"))
		_loose = 0.0
		free = false
		gap = arms.gap
		return grip
	var held: Quaternion = arms.rig.turned("LeftHand").get_rotation_quaternion()
	var chest := Basis(trunk.get_rotation_quaternion().slerp(
			arms.rig.turned("UpperChest").get_rotation_quaternion(), regrip))
	arms.rig.turn("UpperChest", chest)
	grip = arms.place(1, palm.lerp(grip, regrip), main, chest)
	var hip: Vector3 = arms.rig.at("LeftUpperArm") + chest * Vector3(-0.06, -0.46, -0.2)
	var to: Vector3 = hip.lerp(hilt, regrip)
	arms.place(0, to, Basis.IDENTITY, chest)
	_out_of_trunk(arms, to, chest, floor_at)
	# The wrist comes round on the way, not all at once as it takes the hilt.
	var hung: Quaternion = arms.rig.turned("LeftHand").get_rotation_quaternion()
	var by := Basis(hung.slerp(held, regrip))
	# Round the hilt to the guard's side by one way, a share with each tick: the
	# shorter way between two hands so far apart changes from tick to tick.
	if over:
		by = Basis(arms.aimed, 2.0 * Arms.ROUND * regrip) * by
	_laid(arms, arms.rig.at("WeaponL"), chest, by)
	_loose = 1.0 - regrip
	free = _loose > 0.0
	gap = 0.0
	return grip


# The hand turns round the hilt only so far either way, so with its shoulder
# nearly opposite, a little roll of the edge sends it from one side to the other.
# The guard after the strike rolls it across. Whether it will, from the one side:
# the hand then comes back on the guard's side, not turn over in its first tick.
static func _across(arms: Arms, palm: Vector3, other: Basis) -> bool:
	var rig: RefCounted = arms.rig
	var socket: Vector3 = Rig.QUARTER.inverse() * (rig.rest("WeaponL") - rig.rest("LeftHand"))
	var now: Vector3 = -(other * socket)
	var wanted: Vector3 = rig.at("LeftUpperArm") - palm
	now -= arms.aimed * now.dot(arms.aimed)
	wanted -= arms.aimed * wanted.dot(arms.aimed)
	return now.signed_angle_to(wanted, arms.aimed) < SEAM - PI


# A throwing hand follows the stand-in's own path, which is whole from the hilt
# and back to it: nothing is chosen on the way, so nothing can jump.
func _cast(arms: Arms, joints: Dictionary, palm: Vector3, way: Vector3, main: Basis, other: Basis,
		behind: float, trunk: Basis, may_move: bool, length: float) -> Vector3:
	var sword: Transform3D = joints.sword
	var hand: Vector3 = joints.off_hand
	var end: Vector3 = sword.origin - sword.basis.x.normalized() * 0.25
	var away: float = hand.distance_to(
			Geometry3D.get_closest_point_to_segment(hand, end, sword.origin))
	_loose = smoothstep(0.0, THROWN_CLEAR, away)
	free = _loose > 0.0
	arms.aimed = way
	gap = 0.0
	var held: Vector3 = hand
	var grip: Vector3
	if _loose < 1.0:
		grip = arms.hold(palm, way, main, other, behind, trunk, may_move, length)
		gap = arms.gap
		held = arms.rig.at("WeaponL")
	else:
		grip = arms.place(1, palm, main, trunk)
	if not free:
		return grip
	var chest: Basis = arms.rig.turned("UpperChest")
	var to: Vector3 = held.lerp(hand, _loose)
	for attempt: int in 4:
		_place(arms, to, chest, float(joints.get("open", 0.0)) * _loose)
	return grip


# Puts the free hand's palm at a point. open turns it, from hanging off the arm
# toward a palm that faces ahead with the fingers up.
static func _place(arms: Arms, palm: Vector3, chest: Basis, open: float) -> void:
	arms.place(0, palm, Basis.IDENTITY, chest)
	if open <= 0.0:
		return
	var rig: RefCounted = arms.rig
	var socket: Vector3 = rig.rest("WeaponL") - rig.rest("LeftHand")
	var fingers: Vector3 = (rig.rest("LeftMiddleProximal") - rig.rest("LeftHand")).normalized()
	var thumb: Vector3 = rig.rest("LeftThumbMetacarpal") - rig.rest("LeftHand")
	# The palm's own way at rest: square to the fingers and the thumb's side.
	var facing: Vector3 = fingers.cross(thumb).normalized()
	if facing.dot(socket) < 0.0:
		facing = -facing
	var rest := _frame(fingers, facing)
	var wanted := _frame(Vector3(0.15, 1.0, 0.0).normalized(), Vector3.RIGHT)
	var turn: Basis = wanted * rest.inverse()
	var hung: Quaternion = rig.turned("LeftHand").get_rotation_quaternion()
	_laid(arms, palm, chest, Basis(hung.slerp(turn.get_rotation_quaternion(), open)))


# The free hand turned as by has it, its wrist where that puts the palm at the point.
static func _laid(arms: Arms, palm: Vector3, chest: Basis, by: Basis) -> void:
	var socket: Vector3 = arms.rig.rest("WeaponL") - arms.rig.rest("LeftHand")
	arms.place(0, palm - by * socket + chest * socket, Basis.IDENTITY, chest)
	arms.rig.turn("LeftHand", by)


static func _frame(along: Vector3, facing: Vector3) -> Basis:
	var z: Vector3 = (facing - along * facing.dot(along)).normalized()
	return Basis(along, z.cross(along), z)
