# One arm each: puts a palm at a point with the hand turned as the sword asks,
# helping with the shoulder, and closes the fingers.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Reach := preload("res://view/model/reach.gd")

## A shoulder comes this far to help an arm reach, in radians.
const SHRUG: float = 0.6
## The furthest the second hand turns round the hilt from the modelled grip.
const ROUND: float = 1.3
## The closest the second hand slides toward the first to stay on the hilt.
const NEAREST: float = 0.085
const FINGERS: Array[String] = ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal",
		"IndexProximal", "IndexIntermediate", "IndexDistal", "MiddleProximal", "MiddleIntermediate",
		"MiddleDistal", "RingProximal", "RingIntermediate", "RingDistal", "LittleProximal",
		"LittleIntermediate", "LittleDistal"]

var rig: Rig
## Bone name to the rotation that closes it round a hilt.
var curl: Dictionary


func _init(found: Rig, fingers: Dictionary) -> void:
	rig = found
	curl = fingers


## Puts the second hand on the hilt behind the first, which is at grip, the blade
## pointing way. hand is its orientation in the modelled grip.
func second(hand: Basis, grip: Vector3, way: Vector3, behind: float, trunk: Basis) -> void:
	var back: float = behind
	while true:
		var palm: Vector3 = grip - way * back
		var got: Vector3 = place(0, palm, _round_hilt(hand, way, palm), trunk)
		if got.distance_to(palm) < 0.015 or back <= NEAREST:
			return
		back = maxf(back - 0.025, NEAREST)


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
func place(i: int, palm: Vector3, hand: Basis, trunk: Basis) -> Vector3:
	var side: String = "Left" if i == 0 else "Right"
	var socket: String = "Weapon" + ("L" if i == 0 else "R")
	var offset: Vector3 = rig.rest(socket) - rig.rest(side + "Hand")
	var gripping: bool = hand != Basis.IDENTITY
	var wrist: Vector3 = palm - (hand * (Rig.QUARTER.inverse() * offset) if gripping else trunk * offset)
	rig.turn(side + "Shoulder", trunk)
	_shrug(side, wrist, trunk)
	rig.turn(side + "UpperArm", trunk)
	var pole: Vector3 = trunk * Vector3(-0.45, -1.0, -0.6 if i == 0 else 0.6)
	rig.reach(side + "UpperArm", side + "LowerArm", side + "Hand", wrist, pole, Vector3.LEFT)
	if gripping:
		rig.turn_to(side + "Hand", hand)
	else:
		rig.turn(side + "Hand", rig.turned(side + "LowerArm"))
	return rig.at(side + "Hand") + rig.turned(side + "Hand") * offset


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
					Quaternion.IDENTITY.slerp(curl[side + finger], closed))
