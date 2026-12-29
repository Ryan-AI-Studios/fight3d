# The poses a held scene is made of: one set out whole, and the way from one to
# the next. Shared by every fighter's scenes.
extends RefCounted

const AttackPose := preload("res://view/attack_pose.gd")



# Before a blade starts home: the hilt low, before and to the right of the
# scabbard's mouth, and the point across the front of it, never through it.
static func ready_to_sheathe(pose: Dictionary, mouth: Vector3) -> void:
	pose.hand = mouth + Vector3(0.12, 0.04, 0.22)
	pose.blade = Vector3(0.85, 0.1, -0.5).normalized()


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
	pose.hand = (from.hand as Vector3).lerp(to.hand, part)
	pose.blade = _turned(from.blade, to.blade, part)
	for key: String in ["hip", "lean", "yaw"]:
		pose[key] = lerpf(from[key], to[key], part)
	pose.legs = [(from.legs[0] as Vector2).lerp(to.legs[0], part),
			(from.legs[1] as Vector2).lerp(to.legs[1], part)]
	return pose


# Part of the way from one direction to another, always a direction. Between two
# opposite ones the straight way passes through nothing, so it is turned.
static func _turned(from: Vector3, to: Vector3, part: float) -> Vector3:
	var a: Vector3 = from.normalized()
	var b: Vector3 = to.normalized()
	if a.dot(b) > -0.999:
		return a.lerp(b, part).normalized()
	var axis: Vector3 = a.cross(b)
	if axis.length_squared() < 0.000001:
		axis = a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT)
	return a.rotated(axis.normalized(), a.angle_to(b) * part)
