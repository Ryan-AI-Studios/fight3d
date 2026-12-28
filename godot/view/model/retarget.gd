# Carries a stand-in's pose onto a humanoid skeleton, at the model's own limb
# lengths. The stand-in decides where hips, chest, head, feet, hands and sword
# are; knees go its way and elbows hang down and out.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")

## An ankle this high has the stand-in's sole on the floor.
const STAND_ANKLE: float = 0.031
## How far behind the main hand the second one grips.
const GRIP: float = 0.135
## The stand-in's second hand sits this far behind its first.
const STAND_GRIP: float = 0.09
## A shoulder comes this far to help an arm reach, in radians.
const SHRUG: float = 0.6
const MIRROR := Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))
const FINGERS: Array[String] = ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal",
		"IndexProximal", "IndexIntermediate", "IndexDistal", "MiddleProximal", "MiddleIntermediate",
		"MiddleDistal", "RingProximal", "RingIntermediate", "RingDistal", "LittleProximal",
		"LittleIntermediate", "LittleDistal"]

var rig: Rig
## How the weapon lies in the right hand's socket, in the socket bone's space.
var held: Basis
## Bone name to the rotation that closes it round a hilt.
var curl: Dictionary
## Where the main hand and the point are, and which way the edge faces.
var grip: Vector3
var point: Vector3
var edge: Vector3 = Vector3.DOWN
var _height: float
# What the hips are raised by, for the model's longer legs.
var _lift: float
var _sole: float
var _last_tip: Vector3 = Vector3.INF


func _init(found: Rig, stand_height: float, hold: Basis, fingers: Dictionary) -> void:
	rig = found
	held = hold
	curl = fingers
	_height = stand_height
	var model_leg: float = rig.rest("LeftUpperLeg").distance_to(rig.rest("LeftLowerLeg")) \
			+ rig.rest("LeftLowerLeg").distance_to(rig.rest("LeftFoot"))
	_sole = rig.rest("LeftFoot").y
	_lift = _sole - STAND_ANKLE + 0.94 * (model_leg - stand_height * 0.47 * 0.98)


## joints is what the stand-in's joints() gives; floor_at is the floor's height in
## its space.
func apply(joints: Dictionary, floor_at: float) -> void:
	_trunk(joints)
	for i: int in 2:
		_leg(i, joints, floor_at)
	_arms(joints)


func _trunk(joints: Dictionary) -> void:
	var hips: Basis = (joints.hips as Transform3D).basis.orthonormalized()
	var trunk: Basis = (joints.trunk as Transform3D).basis.orthonormalized()
	var head: Basis = (joints.head as Transform3D).basis.orthonormalized()
	var legs: Vector3 = (rig.rest("LeftUpperLeg") + rig.rest("RightUpperLeg")) * 0.5
	var lift: Vector3 = (joints.body as Transform3D).basis.y.normalized() * _lift
	rig.place("Hips", (joints.hips as Transform3D).origin + lift + hips * (rig.rest("Hips") - legs))
	rig.turn("Hips", hips)
	var from: Quaternion = hips.get_rotation_quaternion()
	var to: Quaternion = trunk.get_rotation_quaternion()
	rig.turn("Spine", Basis(from.slerp(to, 0.34)))
	rig.turn("Chest", Basis(from.slerp(to, 0.67)))
	rig.turn("UpperChest", trunk)
	rig.turn("Neck", Basis(to.slerp(head.get_rotation_quaternion(), 0.5)))
	rig.turn("Head", head)


func _leg(i: int, joints: Dictionary, floor_at: float) -> void:
	var side: String = "Left" if i == 0 else "Right"
	var foot: Basis = (joints.feet[i] as Basis).orthonormalized()
	var target: Vector3 = (joints.ankles[i] as Vector3) + foot.y * (_sole - STAND_ANKLE)
	target.y = maxf(target.y, floor_at + 0.03 + (_sole - 0.03) * maxf(foot.y.y, 0.0))
	var line: Vector3 = ((joints.ankles[i] as Vector3) - (joints.legs[i] as Vector3)).normalized()
	var knee: Vector3 = (joints.knees[i] as Vector3) - (joints.legs[i] as Vector3)
	# A straight leg has no bend of its own to copy: it folds the way the hips face.
	var pole: Vector3 = knee - line * knee.dot(line) \
			+ (joints.hips as Transform3D).basis.x.normalized() * 0.02
	rig.reach(side + "UpperLeg", side + "LowerLeg", side + "Foot", target, pole, Vector3.RIGHT)
	rig.turn(side + "Foot", foot)


func _arms(joints: Dictionary) -> void:
	var sword: Transform3D = joints.sword
	var along: Vector3 = sword.basis.x.normalized()
	var tip: Vector3 = sword.origin + along * float(joints.tip)
	_turn_edge(along, -sword.basis.y.normalized(), tip)
	# The weapon's point is down its own -z and its edge toward +y.
	var weapon := Basis(edge.cross(-along), edge, -along)
	var trunk: Basis = (joints.trunk as Transform3D).basis.orthonormalized()
	var right: Basis = weapon * held.inverse()
	grip = _arm(1, sword.origin, right, trunk)
	var free: Vector3 = joints.off_hand
	var loose: float = clampf(free.distance_to(sword.origin - along * STAND_GRIP) / 0.15, 0.0, 1.0)
	var second: Vector3 = (grip - along * GRIP).lerp(free, loose)
	var left: Basis = weapon * MIRROR * held.inverse() * MIRROR
	_arm(0, second, left if loose < 0.5 else Basis.IDENTITY, trunk)
	_fingers("Right", 1.0)
	_fingers("Left", 1.0 - 0.65 * loose)
	point = tip


# The edge leads the point's travel, and faces down when it rests.
func _turn_edge(along: Vector3, resting: Vector3, tip: Vector3) -> void:
	var wanted: Vector3 = resting
	if _last_tip != Vector3.INF:
		var travel: Vector3 = tip - _last_tip
		travel -= along * travel.dot(along)
		if travel.length() > 0.03:
			wanted = travel.normalized()
	_last_tip = tip
	var next: Vector3 = edge.lerp(wanted, 0.5)
	if next.length() < 0.2:
		next = wanted
	next -= along * next.dot(along)
	if next.length() < 0.001:
		next = resting - along * resting.dot(along)
	edge = next.normalized()


# Puts a palm at a point. hand is the socket's orientation, or the identity for a
# hand that just hangs from its arm. Returns where the palm got to.
func _arm(i: int, palm: Vector3, hand: Basis, trunk: Basis) -> Vector3:
	var side: String = "Left" if i == 0 else "Right"
	var socket: String = "Weapon" + ("L" if i == 0 else "R")
	var offset: Vector3 = rig.rest(socket) - rig.rest(side + "Hand")
	var gripping: bool = hand != Basis.IDENTITY
	var wrist: Vector3 = palm - (hand * (Rig.QUARTER.inverse() * offset) if gripping else trunk * offset)
	rig.turn(side + "Shoulder", trunk)
	_shrug(side, wrist, trunk)
	var pole: Vector3 = trunk * Vector3(-0.45, -1.0, -0.6 if i == 0 else 0.6)
	rig.reach(side + "UpperArm", side + "LowerArm", side + "Hand", wrist, pole, Vector3.LEFT)
	if gripping:
		rig.turn_to(side + "Hand", hand)
	else:
		rig.turn(side + "Hand", rig.turned(side + "LowerArm"))
	_untwist(side)
	return rig.at(side + "Hand") + rig.turned(side + "Hand") * offset


# Brings the shoulder forward when the arm alone falls short.
func _shrug(side: String, wrist: Vector3, trunk: Basis) -> void:
	var arm: float = rig.rest(side + "UpperArm").distance_to(rig.rest(side + "LowerArm")) \
			+ rig.rest(side + "LowerArm").distance_to(rig.rest(side + "Hand"))
	var from: Vector3 = rig.at(side + "Shoulder")
	var joint: Vector3 = rig.at(side + "UpperArm")
	var short: float = joint.distance_to(wrist) - arm * 0.985
	if short <= 0.0:
		return
	var now: Vector3 = joint - from
	var axis: Vector3 = now.cross(wrist - from)
	if axis.length() < 0.0001:
		return
	var angle: float = minf(minf(short / maxf(now.length(), 0.01), SHRUG), now.angle_to(wrist - from))
	rig.turn(side + "Shoulder", Basis(axis.normalized(), angle) * trunk)


# The helper bones take half of a wrist's roll, so it does not wring.
func _untwist(side: String) -> void:
	var skeleton: Skeleton3D = rig.skeleton
	var helper: int = rig.id(side + "LowerArmTwist")
	var hand: int = rig.id(side + "Hand")
	if helper < 0:
		return
	var turned: Quaternion = skeleton.get_bone_pose_rotation(hand)
	var axis: Vector3 = skeleton.get_bone_rest(hand).origin.normalized()
	var roll: float = Vector3(turned.x, turned.y, turned.z).dot(axis)
	var twist := Quaternion(axis.x * roll, axis.y * roll, axis.z * roll, turned.w).normalized()
	skeleton.set_bone_pose_rotation(helper, Quaternion.IDENTITY.slerp(twist, 0.5))


func _fingers(side: String, closed: float) -> void:
	for finger: String in FINGERS:
		var bone: int = rig.id(side + finger)
		if bone >= 0 and curl.has(side + finger):
			rig.skeleton.set_bone_pose_rotation(bone,
					Quaternion.IDENTITY.slerp(curl[side + finger], closed))


## Forgets the last point, so that a new round turns no edge after it.
func reset() -> void:
	_last_tip = Vector3.INF
	edge = Vector3.DOWN
