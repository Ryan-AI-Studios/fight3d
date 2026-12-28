# The poses a held scene is made of: one set out whole, and the way from one to
# the next. Shared by every fighter's scenes.
extends RefCounted

const AttackPose := preload("res://view/attack_pose.gd")


# hand and hip are in fractions of the height where they go up.
static func key(height: float, hand: Vector3, blade: Vector3, hip: float, lean: float,
		yaw: float, front: Vector2, back: Vector2) -> Dictionary:
	var pose: Dictionary = AttackPose.guard(height)
	pose.merge({"hand": Vector3(hand.x, height * hand.y, hand.z), "blade": blade.normalized(),
			"hip": height * hip, "lean": lean, "yaw": yaw, "legs": [front, back],
			"tip": 0.0, "lift": 0.0, "spin": 0.0}, true)
	return pose


static func mix(from: Dictionary, to: Dictionary, part: float) -> Dictionary:
	var pose: Dictionary = from.duplicate()
	for key: String in ["hand", "blade"]:
		pose[key] = (from[key] as Vector3).lerp(to[key], part)
	for key: String in ["hip", "lean", "yaw"]:
		pose[key] = lerpf(from[key], to[key], part)
	pose.legs = [(from.legs[0] as Vector2).lerp(to.legs[0], part),
			(from.legs[1] as Vector2).lerp(to.legs[1], part)]
	return pose
