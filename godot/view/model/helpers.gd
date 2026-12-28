# The bones no pose names: they share a joint's turn, so that shoulders do not
# pinch, sleeves and wrists do not wring and the coat stays behind the legs.
# Every bone of the model rests without rotation.
extends RefCounted

const HALF: Dictionary = {"LeftShoulderHalf": "LeftUpperArm", "RightShoulderHalf": "RightUpperArm",
		"RightHandHalf": "RightHand", "LeftHipHalf": "LeftUpperLeg"}


static func drive(skeleton: Skeleton3D) -> void:
	for helper: String in HALF:
		_give(skeleton, helper,
				Quaternion.IDENTITY.slerp(_turn(skeleton, HALF[helper]), 0.5))
	for side: String in ["Left", "Right"]:
		var lower: int = skeleton.find_bone(side + "LowerArm")
		var twist: int = skeleton.find_bone(side + "LowerArmTwist")
		if lower < 0 or twist < 0:
			continue
		var arm: Vector3 = skeleton.get_bone_rest(lower).origin.normalized()
		var fore: Vector3 = skeleton.get_bone_rest(twist).origin.normalized()
		_give(skeleton, side + "UpperArmTwist",
				Quaternion(arm, -0.5 * roll(_turn(skeleton, side + "UpperArm"), arm)))
		_give(skeleton, side + "LowerArmTwist",
				Quaternion(fore, 0.5 * roll(_turn(skeleton, side + "Hand"), fore)))


## How far a rotation rolls around an axis, from -PI to PI.
static func roll(q: Quaternion, axis: Vector3) -> float:
	return wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w), -PI, PI)


static func _turn(skeleton: Skeleton3D, bone: String) -> Quaternion:
	var index: int = skeleton.find_bone(bone)
	return skeleton.get_bone_pose_rotation(index) if index >= 0 else Quaternion.IDENTITY


static func _give(skeleton: Skeleton3D, bone: String, turn: Quaternion) -> void:
	var index: int = skeleton.find_bone(bone)
	if index >= 0:
		skeleton.set_bone_pose_rotation(index, turn)
