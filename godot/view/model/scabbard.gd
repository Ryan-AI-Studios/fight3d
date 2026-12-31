# Turns the scabbard in the sash so that it stays clear of legs and floor, with
# the turns the modeler found for a few poses.
extends RefCounted

const StruckLow := preload("res://view/struck_low.gd")

## Frames are eased toward the pose's turn by this much.
const EASE: float = 0.2
## Faster on the way down to the floor, which its end would go into.
const LANDING: float = 0.45


## Which of the turns suits this state. move is the attack's data, or {}.
static func pose_of(fighter: Dictionary, move: Dictionary) -> String:
	if not move.is_empty() and move.kind == "kick" and move.height == "low":
		return "sweep"
	if StruckLow.share(fighter, float(fighter.action_tick)) > 0.5:
		return "duck"
	match String(fighter.action):
		# Set outright, so that it goes with the hips as they turn over.
		"launched":
			# Coming down to the floor it begins to turn as a lying one does.
			var low: bool = int(fighter.rise) <= 0 and int(fighter.y) < 9000
			return "landing" if low else "flight"
		"fall", "lie", "roll", "rise", "spring":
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
	var named: String = {"flight": "tuck", "landing": "lying"}.get(pose, pose)
	if bone < 0 or not turns.has(named):
		return
	var yxz: Array = turns[named]
	# A hand that drew it back has let go.
	skeleton.set_bone_pose_position(bone, skeleton.get_bone_rest(bone).origin)
	var wanted := Quaternion.from_euler(Vector3(deg_to_rad(yxz[1]), deg_to_rad(yxz[0]), deg_to_rad(yxz[2])))
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(wanted, {"flight": 1.0, "landing": LANDING}.get(pose, EASE)))
