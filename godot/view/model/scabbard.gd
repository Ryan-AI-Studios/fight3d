# Turns the scabbard in the sash so that it stays clear of legs and floor, with
# the turns the modeler found for a few poses.
extends RefCounted

## Frames are eased toward the pose's turn by this much.
const EASE: float = 0.2
## A launched fighter this low is about to lie, in the rules' units.
const NEAR: int = 5000


## Which of the turns suits this state. move is the attack's data, or {}.
static func pose_of(fighter: Dictionary, move: Dictionary) -> String:
	if not move.is_empty() and move.kind == "kick" and move.height == "low":
		return "sweep"
	match String(fighter.action):
		# In the air it goes with the legs, as in a jump; the lying turn hangs it
		# across a body that turns over.
		"launched":
			return "lying" if int(fighter.rise) < 0 and int(fighter.y) < NEAR else "tuck"
		"fall", "lie", "roll", "rise":
			return "lying"
		"duck":
			return "duck"
		"dash", "step":
			return "dash"
		"takeoff", "air":
			return "tuck"
	return "stand"


static func turn(skeleton: Skeleton3D, turns: Dictionary, pose: String) -> void:
	var bone: int = skeleton.find_bone("Scabbard")
	if bone < 0 or not turns.has(pose):
		return
	var yxz: Array = turns[pose]
	var wanted := Quaternion.from_euler(Vector3(deg_to_rad(yxz[1]), deg_to_rad(yxz[0]), deg_to_rad(yxz[2])))
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(wanted, EASE))
