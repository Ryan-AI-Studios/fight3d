# What get_up.gd does where he touches the floor: the back he rolls up and the
# hand laid flat to carry him.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")

const FINGERS: Array[String] = ["Thumb", "Index", "Middle", "Ring", "Little"]
const SPREAD: Dictionary = {"LeftThumbProximal": -30.0, "LeftIndexProximal": -14.0,
		"LeftRingProximal": 12.0, "LeftLittleProximal": 24.0}
## What of his back may carry him as he rolls up it, and how far each bone is
## from the skin, in metres.
const CONTACT: Dictionary = {"Hips": 0.10, "Spine": 0.09, "Chest": 0.10, "UpperChest": 0.10,
		"LeftUpperArm": 0.07, "RightUpperArm": 0.07, "Neck": 0.05, "Head": 0.14}
## The staff's seat reaches this much further round its hips.
const FUR: float = 0.05
const SHOULDERS: float = -0.62


## Moves the key's hips so that the lowest of his back is on the floor, and, if
## held, his shoulders stay where they lay: he rolls up it instead of lifting.
static func pin(rig: Rig, key: Dictionary, high: float, floor_at: float, amount: float,
		held: bool) -> void:
	var low: float = INF
	for bone: String in CONTACT:
		low = minf(low, rig.at(bone).y - floor_at - float(CONTACT[bone])
				- (0.0 if held or bone != "Hips" else FUR))
	var along: float = 0.0
	if held:
		along = SHOULDERS - (rig.at("LeftUpperArm").x + rig.at("RightUpperArm").x) * 0.5
	key.hips += Vector3(along, -low, 0.0) * amount / high


## The free hand laid on the floor, palm down and fingers spread, by this much.
## The art's hands hang at rest, so the palm is found from the thumb's side.
static func press(rig: Rig, rest: RefCounted, part: float) -> void:
	if part <= 0.0 or rig.id("LeftThumbProximal") < 0:
		return
	var wrist: Vector3 = rig.rest("LeftHand")
	var fingers: Vector3 = (rig.rest("LeftMiddleProximal") - wrist).normalized()
	var palm: Vector3 = fingers.cross(rig.rest("LeftThumbProximal") - wrist).normalized()
	var flat: Basis = rest.frame(Vector3.RIGHT, Vector3.DOWN) \
			* (rest.frame(fingers, palm) as Basis).inverse()
	rig.turn("LeftHand", rig.turned("LeftHand").orthonormalized().slerp(flat.orthonormalized(), part))
	# A fist opens first, or only the knuckles would turn.
	var skeleton: Skeleton3D = rig.skeleton
	for finger: String in FINGERS:
		for joint: String in ["Proximal", "Intermediate", "Distal"]:
			var id: int = skeleton.find_bone("Left" + finger + joint)
			if id >= 0:
				skeleton.set_bone_pose_rotation(id, skeleton.get_bone_pose_rotation(id).slerp(
						skeleton.get_bone_rest(id).basis.get_rotation_quaternion(), part))
	for bone: String in SPREAD:
		if rig.id(bone) >= 0:
			rig.turn(bone, Basis(Vector3.UP, deg_to_rad(float(SPREAD[bone]) * part))
					* rig.turned(bone).orthonormalized())
