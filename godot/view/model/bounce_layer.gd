# Lays the ready bounce over a drawn fighter whose pose is already solved: the
# hips move, the legs are bent again to the same toes, and the chest turns with
# the arms and the weapon on it. The next pose is solved without any of it.
extends RefCounted

const Bounce := preload("res://view/bounce.gd")
const Rig := preload("res://view/model/rig.gd")
const BONES: Array[String] = ["Hips", "Spine", "Neck", "Head", "LeftUpperLeg", "LeftLowerLeg",
		"LeftFoot", "LeftToes", "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]

var bounce := Bounce.new()
## Where the layer last took the weapon, from where the pose has it.
var moved := Transform3D.IDENTITY
var _rig: Rig
var _was: Array[Quaternion] = []
var _stood: Vector3


func _init(rig: Rig) -> void:
	_rig = rig


## Takes the last layer off, before the next pose is solved.
func off() -> void:
	if _was.is_empty():
		return
	for k: int in BONES.size():
		if _rig.id(BONES[k]) >= 0:
			_rig.skeleton.set_bone_pose_rotation(_rig.id(BONES[k]), _was[k])
	_rig.skeleton.set_bone_pose_position(_rig.id("Hips"), _stood)
	_was = []


## Draws this tick's bounce over the pose. Returns the joints as they are then,
## for what swings after it.
func on(joints: Dictionary, fighter: Dictionary, springy: bool, move: Dictionary, clock: float,
		attack_time: float) -> Dictionary:
	var by: PackedFloat32Array = bounce.lay(fighter, springy, clock, attack_time,
			move.get("start", 8))
	moved = Transform3D.IDENTITY
	if by == Bounce._none():
		return joints
	var skeleton: Skeleton3D = _rig.skeleton
	for bone: String in BONES:
		_was.append(skeleton.get_bone_pose_rotation(_rig.id(bone)) if _rig.id(bone) >= 0
				else Quaternion.IDENTITY)
	_stood = skeleton.get_bone_pose_position(_rig.id("Hips"))
	var legs: Array = [_leg("Left"), _leg("Right")]
	var head: Basis = _rig.turned("Head")
	var neck: Basis = _rig.turned("Neck")
	var side: Vector3 = (joints.trunk as Transform3D).basis.z.normalized()
	var step := Vector3(by[Bounce.FORE], by[Bounce.UP], 0.0)
	_rig.place("Hips", _rig.at("Hips") + step)
	# A lean and a roll the head goes with; a turn it does not: his eyes stay on
	# the other.
	var tip := Basis(Vector3.RIGHT, by[Bounce.ROLL]) * Basis(side, -by[Bounce.LEAN])
	var turn: Basis = tip * Basis(Vector3.UP, by[Bounce.TURN])
	var at: Vector3 = _rig.at("Spine")
	_rig.turn("Spine", turn * _rig.turned("Spine"))
	_rig.turn("Neck", tip.slerp(turn, 0.5) * neck)
	_rig.turn("Head", tip * head)
	moved = Transform3D(turn, at - turn * at) * Transform3D(Basis.IDENTITY, step)
	for i: int in 2:
		_stand("Left" if i == 0 else "Right", legs[i], by[Bounce.HEEL + i],
				Vector3(by[Bounce.TRAVEL], by[Bounce.AIR], 0.0))
	var out: Dictionary = joints.duplicate()
	var hips: Transform3D = joints.hips
	out.hips = Transform3D(hips.basis, hips.origin + step)
	if joints.has("staff"):
		out.staff = moved * (joints.staff as Transform3D)
	return out


# A leg as the pose has it: the ankle, which way the knee goes, and how the foot
# and toes are turned.
func _leg(side: String) -> Array:
	var foot: Basis = _rig.turned(side + "Foot")
	var ankle: Vector3 = _rig.at(side + "Foot")
	var hip: Vector3 = _rig.at(side + "UpperLeg")
	var line: Vector3 = (ankle - hip).normalized()
	var knee: Vector3 = _rig.at(side + "LowerLeg") - hip
	knee -= line * knee.dot(line)
	# A straight leg says nothing of where its knee goes: the way the foot does.
	if knee.length() < 0.01:
		knee += foot.x * 0.02
	return [ankle, knee, foot,
			_rig.turned(side + "Toes") if _rig.id(side + "Toes") >= 0 else Basis.IDENTITY]


# Bends a leg again so that its foot is where it was, out by shift, the heel up
# about its ball.
func _stand(side: String, leg: Array, heel: float, shift: Vector3) -> void:
	var foot: Basis = leg[2]
	var target: Vector3 = (leg[0] as Vector3) + shift
	if heel > 0.001 and _rig.id(side + "Toes") >= 0:
		var ball: Vector3 = foot * (_rig.rest(side + "Toes") - _rig.rest(side + "Foot"))
		var up := Basis((-ball).cross(Vector3.UP).normalized(), heel)
		target += ball - up * ball
		foot = up * foot
	_rig.reach(side + "UpperLeg", side + "LowerLeg", side + "Foot", target, leg[1], Vector3.RIGHT)
	_rig.turn(side + "Foot", foot)
	if _rig.id(side + "Toes") >= 0:
		_rig.turn(side + "Toes", leg[3])
