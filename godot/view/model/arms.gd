# One arm each: puts a palm at a point with the hand turned as the sword asks,
# helping with the shoulder, and closes the fingers.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Reach := preload("res://view/model/reach.gd")
const SwordElbow := preload("res://view/model/sword_elbow.gd")

## A shoulder comes this far to help an arm reach, in radians.
const SHRUG: float = 0.6
## The furthest the second hand turns round the hilt from the modelled grip.
const ROUND: float = 1.3
## A second hand left further than this from its place lets go.
const ON_HILT: float = 0.019
## The furthest the chest turns right for a second arm in the trunk, in radians,
## and how much of it each meter inside asks for.
const TURN_OUT: float = 0.6
const TURN_PER_METER: float = 4.0
## The furthest the chest turns, and the hilt moves, to meet the second hand.
## Which way each elbow bends unless swung, in the chest's space.
const POLE_LEFT := Vector3(-0.45, -1.0, -0.6)
const POLE_RIGHT := Vector3(-0.45, -1.0, 0.6)
const CHEST: float = 0.7
const HILT_MOVE: float = 0.22
## A shoulder starts to rise with its arm this far from hanging, and has risen
## all the way here, in radians: full where the modeler posed an overhead drop.
const RISE_FROM: float = PI / 3.0
const RISE_FULL: float = PI * 0.75
const FINGERS: Array[String] = ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal",
		"IndexProximal", "IndexIntermediate", "IndexDistal", "MiddleProximal", "MiddleIntermediate",
		"MiddleDistal", "RingProximal", "RingIntermediate", "RingDistal", "LittleProximal",
		"LittleIntermediate", "LittleDistal"]

var rig: Rig
## Holds the elbows to a person's range and out of the trunk, or null for a
## fighter whose elbows go where they are sent.
var elbows: SwordElbow
## The rule a sword fighter has. A cast and being struck are not held to it: it
## would snap the arms as one gave way to the other.
var minded: SwordElbow:
	set(value):
		minded = value
		elbows = value
## How much of the way out of the belly a hilt may be moved: none on live ticks.
var room: float = 1.0
## A cut or thrust is being made: the sword arm's elbow goes round the trunk too.
var cutting: bool = false
# False while hold() is only trying places for the second hand.
var _clear: bool = true
## How much further the rear hand's middle fingers close: more than 1 for a hilt.
var rear_curl: float = REAR_CURL
## How far a shoulder rises with an arm held high, in radians: for a fighter whose
## shoulder would otherwise be squashed by it.
var rise: float = 0.0
## These fingers of the rear hand close this much further, to sit on the hilt.
const SEATED: Array[String] = ["MiddleProximal", "MiddleIntermediate", "RingProximal",
		"RingIntermediate"]
const REAR_CURL: float = 1.12
## Bone name to the rotation that closes it round a hilt.
var curl: Dictionary


func _init(found: Rig, fingers: Dictionary) -> void:
	rig = found
	curl = fingers


## How far apart the second hand and its place on the hilt were left by hold().
var gap: float = 0.0
## Which way hold() left the sword pointing.
var aimed: Vector3 = Vector3.RIGHT


## Puts both hands on the hilt: the main one at palm, the second at the hilt's
## end. The chest turns to bring the second shoulder in, and when may_move the
## hilt comes toward it too, turning so that the point stays where it was. Returns
## where the main hand got to.
func hold(palm: Vector3, way: Vector3, main: Basis, other: Basis, behind: float, trunk: Basis,
		may_move: bool, length: float) -> Vector3:
	var tip: Vector3 = palm + way * length
	var target: Vector3 = palm
	var yaw: float = 0.0
	var best: Array = []
	_clear = false
	for attempt: int in 9:
		var chest: Basis = Basis(Vector3.UP, yaw) * trunk
		rig.turn("UpperChest", chest)
		var got: Vector3 = place(1, target, main, chest)
		var aim: Vector3 = way
		var on: Basis = main
		var under: Basis = other
		if may_move:
			aim = (tip - got).normalized()
			var turned := Basis(Quaternion(way, aim))
			on = turned * main
			under = turned * other
			got = place(1, target, on, chest)
		var wanted: Vector3 = got - aim * behind
		var short: Vector3 = place(0, wanted, _round_hilt(under, aim, wanted), chest) - wanted
		var strayed: float = 0.0 if may_move else got.distance_to(palm)
		var score: float = short.length() + maxf(strayed - 0.01, 0.0) * 4.0
		if best.is_empty() or score < best[0]:
			best = [score, yaw, target, aim, on, under]
		if score < 0.012:
			break
		var middle: Vector3 = rig.at("UpperChest")
		var now: Vector3 = rig.at("LeftUpperArm") - middle
		var toward: Vector3 = wanted - middle
		var turn: float = Vector2(now.x, -now.z).angle_to(Vector2(toward.x, -toward.z))
		yaw = clampf(yaw + clampf(turn, -0.14, 0.14), -CHEST, CHEST)
		if may_move and attempt > 0:
			target = palm + (target + short * 0.8 - palm).limit_length(HILT_MOVE)
	# Again as the best try had it.
	_clear = true
	var chest: Basis = Basis(Vector3.UP, best[1]) * trunk
	rig.turn("UpperChest", chest)
	aimed = best[3]
	var got: Vector3 = place(1, best[2], best[4], chest)
	var wanted: Vector3 = got - aimed * behind
	gap = (place(0, wanted, _round_hilt(best[5], aimed, wanted), chest) - wanted).length()
	return _out_of_trunk(best, behind, chest, got)


# A second arm that is in the trunk takes the hilt out with it, then turns the
# chest to bring its shoulder round; one just short of the hilt draws it in. The
# hilt stays put on a live tick.
func _out_of_trunk(best: Array, behind: float, chest: Basis, got: Vector3) -> Vector3:
	if elbows == null:
		return got
	var moved := Vector3.ZERO
	var held: Vector3 = got
	var furthest: float = SwordElbow.FURTHEST * room
	if gap > ON_HILT and room > 0.0:
		var near: Vector3 = ((rig.at("LeftUpperArm") - (held - aimed * behind)).normalized() * gap) \
				.limit_length(furthest)
		var tried: Array = _moved(best, behind, chest, near)
		if tried[1] < gap:
			moved = near
			held = tried[0]
			gap = tried[1]
		else:
			_moved(best, behind, chest, moved)
	var deep: float = sunk_arm()
	for again: int in 5:
		if deep <= 0.0 or room <= 0.0:
			break
		var next: Vector3 = (moved + chest * Vector3.RIGHT * deep).limit_length(furthest)
		var tried: Array = _moved(best, behind, chest, next)
		if tried[1] > maxf(gap, ON_HILT):
			# Back to the last that the hand could reach.
			_moved(best, behind, chest, moved)
			break
		moved = next
		held = tried[0]
		gap = tried[1]
		deep = sunk_arm()
	var turned: float = 0.0
	for again: int in 4:
		if deep <= 0.0 or turned <= -TURN_OUT:
			break
		var next: float = maxf(turned - deep * TURN_PER_METER, -TURN_OUT)
		var round_to: Basis = Basis(Vector3.UP, next) * chest
		rig.turn("UpperChest", round_to)
		var tried: Array = _moved(best, behind, round_to, moved)
		var now: float = sunk_arm()
		if tried[1] > maxf(gap, ON_HILT) or (tried[0] as Vector3).distance_to(held) > 0.005 or now >= deep:
			rig.turn("UpperChest", Basis(Vector3.UP, turned) * chest)
			_moved(best, behind, Basis(Vector3.UP, turned) * chest, moved)
			break
		turned = next
		held = tried[0]
		gap = tried[1]
		deep = now
	return held


## How deep the second arm is in the trunk, as posed, or 0 where it is not minded.
func sunk_arm() -> float:
	return 0.0 if elbows == null else elbows.inside(elbows.posed(rig), rig.at("LeftLowerArm"), rig.at("LeftHand"))


# Both hands placed as hold() chose, the hilt moved by: where the main hand got
# to, and how far short the second was left.
func _moved(best: Array, behind: float, chest: Basis, by: Vector3) -> Array:
	var got: Vector3 = place(1, best[2] + by, best[4], chest)
	var wanted: Vector3 = got - aimed * behind
	return [got, (place(0, wanted, _round_hilt(best[5], aimed, wanted), chest) - wanted).length()]


# The second hand may sit anywhere round the hilt: it takes the side that brings
# its wrist toward its shoulder.
func _round_hilt(hand: Basis, way: Vector3, palm: Vector3) -> Basis:
	var socket: Vector3 = Rig.QUARTER.inverse() * (rig.rest("WeaponL") - rig.rest("LeftHand"))
	var now: Vector3 = -(hand * socket)
	var wanted: Vector3 = rig.at("LeftUpperArm") - palm
	now -= way * now.dot(way)
	wanted -= way * wanted.dot(way)
	if now.length() < 0.001 or wanted.length() < 0.001:
		return hand
	return Basis(way, clampf(now.signed_angle_to(wanted, way), -ROUND, ROUND)) * hand


## Puts a palm at a point. hand is the socket's orientation, or the identity for a
# hand that just hangs from its arm. Returns where the palm got to.
## toward, when given, is the way the elbow goes in place of the usual one.
func place(i: int, palm: Vector3, hand: Basis, trunk: Basis, swing: float = 0.0,
		toward: Vector3 = Vector3.ZERO) -> Vector3:
	var side: String = "Left" if i == 0 else "Right"
	var socket: String = "Weapon" + ("L" if i == 0 else "R")
	var offset: Vector3 = rig.rest(socket) - rig.rest(side + "Hand")
	var gripping: bool = hand != Basis.IDENTITY
	var wrist: Vector3 = palm - (hand * (Rig.QUARTER.inverse() * offset) if gripping else trunk * offset)
	rig.turn(side + "Shoulder", trunk)
	_shrug(side, wrist, trunk)
	rig.turn(side + "UpperArm", trunk)
	var pole: Vector3 = _pole(i, wrist, trunk, swing, toward)
	rig.reach(side + "UpperArm", side + "LowerArm", side + "Hand", wrist, pole, Vector3.LEFT)
	if _raise(side, trunk):
		rig.turn(side + "UpperArm", trunk)
		pole = _pole(i, wrist, trunk, swing, toward)
		rig.reach(side + "UpperArm", side + "LowerArm", side + "Hand", wrist, pole, Vector3.LEFT)
	if gripping:
		rig.turn_to(side + "Hand", hand)
	else:
		rig.turn(side + "Hand", rig.turned(side + "LowerArm"))
	return rig.at(side + "Hand") + rig.turned(side + "Hand") * offset


# Which way the elbow goes. The sword arm's clearance of the trunk is the
# wrist's to choose; the other arm only has to keep out of it.
func _pole(i: int, wrist: Vector3, trunk: Basis, swing: float, toward: Vector3) -> Vector3:
	var side: String = "Left" if i == 0 else "Right"
	if elbows == null or toward != Vector3.ZERO:
		var pole: Vector3 = trunk * (POLE_LEFT if i == 0 else POLE_RIGHT) if toward == Vector3.ZERO \
				else toward
		if swing != 0.0:
			var line: Vector3 = (wrist - rig.at(side + "UpperArm")).normalized()
			pole = (pole - line * pole.dot(line)).normalized().rotated(line, swing)
		return pole
	var shoulder: Vector3 = rig.at(side + "UpperArm")
	var outward: float = -1.0 if i == 0 else 1.0
	var asked: float = SwordElbow.BASE + rad_to_deg(swing)
	if _clear and (i == 0 or (cutting and room > 0.0)):
		asked = lerpf(asked, elbows.cleared(elbows.posed(rig), shoulder, wrist, trunk, outward, asked,
				rig.rest(side + "UpperArm").distance_to(rig.rest(side + "LowerArm")),
				rig.rest(side + "LowerArm").distance_to(rig.rest(side + "Hand"))), 1.0 if i == 0 else room)
	return SwordElbow.pole(shoulder, wrist, trunk, outward, asked)


# Lifts the shoulder by how high the arm has come, as solved without it. Says
# whether it moved, so that the arm is solved again from there.
func _raise(side: String, trunk: Basis) -> bool:
	if rise <= 0.0:
		return false
	var joint: Vector3 = rig.at(side + "UpperArm")
	var arm: Vector3 = rig.at(side + "LowerArm") - joint
	var by: float = rise * smoothstep(RISE_FROM, RISE_FULL, arm.angle_to(-trunk.y))
	var axis: Vector3 = (joint - rig.at(side + "Shoulder")).cross(trunk.y)
	if by <= 0.0 or axis.length() < 0.0001:
		return false
	rig.turn(side + "Shoulder", Basis(axis.normalized(), by) * rig.turned(side + "Shoulder"))
	return true


# Brings the shoulder forward when the arm alone falls short.
func _shrug(side: String, wrist: Vector3, trunk: Basis) -> void:
	var from: Vector3 = rig.at(side + "Shoulder")
	var joint: Vector3 = rig.at(side + "UpperArm")
	var short: float = joint.distance_to(wrist) - Reach.arm(rig, side) * 0.985
	if short <= 0.0:
		return
	var now: Vector3 = joint - from
	var axis: Vector3 = now.cross(wrist - from)
	if axis.length() < 0.0001:
		return
	var angle: float = minf(minf(short / maxf(now.length(), 0.01), SHRUG), now.angle_to(wrist - from))
	rig.turn(side + "Shoulder", Basis(axis.normalized(), angle) * trunk)


func close(side: String, closed: float) -> void:
	for finger: String in FINGERS:
		var bone: int = rig.id(side + finger)
		if bone >= 0 and curl.has(side + finger):
			rig.skeleton.set_bone_pose_rotation(bone,
					Quaternion.IDENTITY.slerp(curl[side + finger],
							closed * (rear_curl if side == "Left" and SEATED.has(finger) else 1.0)))
