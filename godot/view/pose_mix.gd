# Part of the way from one pose of an attack to another.
extends RefCounted


static func blend(from: Dictionary, to: Dictionary, part: float) -> Dictionary:
	var result: Dictionary = {}
	result.hand = (from.hand as Vector3).lerp(to.hand, part)
	result.blade = _turn(from.blade, to.blade, part)
	for key: String in ["length", "hip", "lean", "yaw"]:
		result[key] = lerpf(from[key], to[key], part)
	result.legs = [(from.legs[0] as Vector2).lerp(to.legs[0], part),
			(from.legs[1] as Vector2).lerp(to.legs[1], part)]
	return result


# Turns one direction into another at full length. Exactly opposite ones have no
# single arc between them, so any side will do.
static func _turn(from: Vector3, to: Vector3, part: float) -> Vector3:
	var start: Vector3 = from.normalized()
	var end: Vector3 = to.normalized()
	var axis: Vector3 = start.cross(end)
	if axis.length() < 0.001:
		axis = start.cross(Vector3.UP if absf(start.y) < 0.9 else Vector3.RIGHT)
	return start.rotated(axis.normalized(), start.angle_to(end) * part)
