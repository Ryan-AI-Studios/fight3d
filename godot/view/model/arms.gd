# One arm each: a palm put at a point, turned as the sword asks, the shoulder helping; fingers.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Reach := preload("res://view/model/reach.gd")
const ThrustPose := preload("res://view/thrust_pose.gd")
const SwordElbow := preload("res://view/model/sword_elbow.gd")
const HiltRoom := preload("res://view/model/hilt_room.gd")

## How far a shoulder comes to help a reach, in radians.
const SHRUG: float = 0.6
## The furthest the second hand turns round the hilt.
const ROUND: float = 1.3
## The strike's planned way out for the second arm, as sword_plan.gd has it, or []
## to look for one; and what looking found, for making a plan.
var planned: Array = []
var found: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
## A second hand left further than this from its place lets go.
const ON_HILT: float = 0.019
## Which way each elbow bends unless swung, in the chest's space.
const POLE_LEFT := Vector3(-0.45, -1.0, -0.6)
const POLE_RIGHT := Vector3(-0.45, -1.0, 0.6)
## The furthest the chest turns, and the hilt moves, to meet the second hand.
const CHEST: float = 0.7
const HILT_MOVE: float = 0.22
## How far the chest is kept from turning or leaning for room, 0 to 1: the sword going home or a strike.
var firm: float = 0.0:
	get: return maxf(firm, struck)
var struck: float = 0.0
## How far the chest's turn to reach comes on with the need, 0 to 1.
var gentle: float = 0.0
## A shoulder rises from 30 degrees of the arm's lift to 150.
const RISE_FROM: float = PI / 6.0
## A rise under this is not worth a second solve, as in guard.
const RISE_LEAST: float = 0.01
const RISE_FULL: float = PI * 5.0 / 6.0
const FINGERS: Array[String] = ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal",
		"IndexProximal", "IndexIntermediate", "IndexDistal", "MiddleProximal", "MiddleIntermediate",
		"MiddleDistal", "RingProximal", "RingIntermediate", "RingDistal", "LittleProximal",
		"LittleIntermediate", "LittleDistal"]

var rig: Rig
## Holds the elbows in range and out of the trunk, or null where they go as sent.
var elbows: SwordElbow
## The actions of a struck fighter.
const STRUCK: Array[String] = ["stagger", "launched", "fall", "lie", "roll", "rise", "spring"]
## Where his arms are not raised by his own will, a shoulder does not rise with
## them: the rise would take a struck or guarding elbow past its range.
const UNWILLED: Array[String] = STRUCK + ["blockstun", "guard"]
var _willed: bool = true
## The most a shoulder's rise changes in a tick: it neither drops nor springs.
const RISE_TICK: float = PI / 30.0
# Each shoulder's rise in this pose and the last, in radians, and how far it may
# be from the last: anything at all after a reset.
var _risen: Array[float] = [0.0, 0.0]
var _had: Array[float] = [0.0, 0.0]
var _may: float = INF
var _fresh: bool = true
var _bare: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
## Ticks in which the rule comes back to a dazed fighter.
const COMES: float = 10.0
var _share: float = 1.0
## A sword fighter's rule, not held in a cast or struck: the arms would snap.
var minded: SwordElbow:
	set(value):
		minded = value
		elbows = value
## Says what the fighter is doing, before he is posed.
func mind(action: String, ticks: float, move: Dictionary, step: float = INF) -> void:
	_may = INF if _fresh or step == INF else RISE_TICK * step
	_fresh = false
	_had = _risen.duplicate()
	_risen = [0.0, 0.0]
	# Trunk and second hand go by the shoulders: left risen, they swap every tick.
	for i: int in 2:
		if _had[i] >= RISE_LEAST:
			rig.skeleton.set_bone_pose_rotation(rig.id(["Left", "Right"][i] + "Shoulder"), _bare[i])
	_share = smoothstep(0.0, COMES, ticks) if action == "dazed" else 1.0
	elbows = null if move.has("cast") or action in STRUCK else minded
	# A thrust holds no arm high, and its chest turn is chosen so finely that a part
	# raised shoulder flips it on a live tick.
	_willed = not action in UNWILLED and not (not move.is_empty() and ThrustPose.is_thrust(move))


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
## HiltRoom's last answer while standing about.
var kept: Array = []
## Forgets what the last poses left.
func reset() -> void:
	kept = []
	_fresh = true
	_risen = [0.0, 0.0]
	if minded != null:
		minded.forget()


## Puts both hands on the hilt: the main one at palm, the second at its end. The
## chest turns to bring the second shoulder in, and when may_move the hilt comes
## too, the point staying where it was. Returns where the main hand got to.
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
		var short: Vector3 = place(0, wanted, HiltRoom.round_hilt(self, under, aim, wanted), chest) - wanted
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
		yaw = clampf(yaw + clampf(turn, -0.14, 0.14), -CHEST, CHEST) * (1.0 - firm)
		if may_move and attempt > 0:
			target = palm + (target + short * 0.8 - palm).limit_length(HILT_MOVE)
	# Again as the best try had it.
	_clear = true
	var chest: Basis = Basis(Vector3.UP, best[1]) * trunk
	rig.turn("UpperChest", chest)
	aimed = best[3]
	var before: Variant = HiltRoom.as_before(self, best, behind, chest)
	if before != null:
		return before
	var got: Vector3 = place(1, best[2], best[4], chest)
	var wanted: Vector3 = got - aimed * behind
	gap = (place(0, wanted, HiltRoom.round_hilt(self, best[5], aimed, wanted), chest) - wanted).length()
	return HiltRoom.out_of_trunk(self, best, behind, chest, got)


## How deep the second arm is in the trunk, as posed, or 0 where it is not minded.
func sunk_arm() -> float:
	if elbows == null:
		return 0.0
	var trunk: Array = elbows.posed(rig)
	var elbow: Vector3 = rig.at("LeftLowerArm")
	return maxf(elbows.inside(trunk, elbow, rig.at("LeftHand")),
			elbows.headed(rig.at("LeftUpperArm"), elbow, rig.at("LeftHand")))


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
	# The joint is back in its socket before each placing.
	var joint: int = rig.id(side + "UpperArm")
	rig.skeleton.set_bone_pose_position(joint, rig.skeleton.get_bone_rest(joint).origin)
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
		return _free(i, wrist, trunk, swing, toward)
	var shoulder: Vector3 = rig.at(side + "UpperArm")
	var outward: float = -1.0 if i == 0 else 1.0
	var asked: float = rad_to_deg(swing)
	var share: float = float(planned[6]) if _clear and not planned.is_empty() else 0.0
	var as_planned: float = asked + float(planned[4 + i]) * (1.0 if i == 0 else room) if share > 0.0 else 0.0
	if share >= 1.0:
		asked = as_planned
	elif _clear and (i == 0 or (cutting and room > 0.0)):
		asked = lerpf(asked, elbows.cleared(elbows.posed(rig), shoulder, wrist, trunk, outward, asked,
				rig.rest(side + "UpperArm").distance_to(rig.rest(side + "LowerArm")),
				rig.rest(side + "LowerArm").distance_to(rig.rest(side + "Hand"))), 1.0 if i == 0 else room)
	if share > 0.0 and share < 1.0:
		asked = lerpf(asked, as_planned, share)
	if _clear and planned.is_empty():
		found[4 + i] = asked - rad_to_deg(swing)
	var pole: Vector3 = SwordElbow.pole(shoulder, wrist, trunk, outward, asked)
	if _share >= 1.0:
		return pole
	var from: Vector3 = _free(i, wrist, trunk, swing, toward).normalized()
	var to: Vector3 = pole.normalized()
	# Two opposite ways have no way between them: it goes round the arm's line.
	if from.dot(to) < -0.999:
		return from.rotated((wrist - rig.at(side + "UpperArm")).normalized(), PI * _share)
	return from.slerp(to, _share)


# The way an elbow goes under no rule.
func _free(i: int, wrist: Vector3, trunk: Basis, swing: float, toward: Vector3) -> Vector3:
	var pole: Vector3 = trunk * (POLE_LEFT if i == 0 else POLE_RIGHT) if toward == Vector3.ZERO \
			else toward
	if swing != 0.0:
		var side: String = "Left" if i == 0 else "Right"
		var line: Vector3 = (wrist - rig.at(side + "UpperArm")).normalized()
		pole = (pole - line * pole.dot(line)).normalized().rotated(line, swing)
	return pole


# Lifts the shoulder by how high the arm has come, as solved without it. Says
# whether it moved, so that the arm is solved again from there.
func _raise(side: String, trunk: Basis) -> bool:
	if rise <= 0.0:
		return false
	var joint: Vector3 = rig.at(side + "UpperArm")
	var arm: Vector3 = rig.at(side + "LowerArm") - joint
	var up: float = arm.angle_to(-trunk.y)
	var i: int = 0 if side == "Left" else 1
	var by: float = rise * smoothstep(RISE_FROM, RISE_FULL, up) if _willed else 0.0
	by = clampf(by, _had[i] - _may, _had[i] + _may)
	var axis: Vector3 = (joint - rig.at(side + "Shoulder")).cross(trunk.y)
	_risen[i] = by if axis.length() >= 0.0001 else 0.0
	_bare[i] = rig.skeleton.get_bone_pose_rotation(rig.id(side + "Shoulder"))
	if _risen[i] < RISE_LEAST:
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
