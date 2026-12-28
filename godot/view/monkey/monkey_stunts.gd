# His attacks that go in feet first: the stamp with both feet and the slide.
extends RefCounted


## The most the hips are meant to travel in one tick, in meters.
const PACE: float = 0.08

## ready is the guard with the right palm as hand, target where the blow lands.
static func at(stunt: String, move: Dictionary, time: float, ready: Dictionary,
		target: Vector3) -> Dictionary:
	var start: float = float(move.start) - 1.0
	var end: float = start + float(move.live) - 1.0
	var total: float = maxf(float(move.total), end + 1.0)
	if stunt == "stamp":
		return _leap(time, start, end, total, ready, _stamp(ready, target))
	return _leap(time, start, end, total, ready, _slide(ready, target))


# Gathered low, held, up and out in a few ticks, and back down.
static func _leap(time: float, start: float, end: float, total: float, ready: Dictionary,
		struck: Dictionary) -> Dictionary:
	var low: Dictionary = ready.merged({"hip": 0.36, "lean": 0.7, "glance": -0.8,
			"hand": Vector3(-0.1, 0.62, 0.34), "dir": struck.gather, "grip": -0.2, "grip2": 0.15,
			"tail": Vector3(0.9, 0.0, 1.2)}, true)
	var far: float = maxf(float(struck.get("drive", 0.0)), 0.0)
	var spring: float = start - clampf(ceilf(far / PACE), 7.0, start - 2.0)
	# Too far to cross after a crouch: he is on his way from the first tick.
	if spring < 6.0 and time < start:
		return _between(ready, struck, pow(time / maxf(start, 1.0), 1.1))
	if time < spring:
		return _between(ready, low, smoothstep(0.0, 1.0, time / maxf(spring * 0.8, 1.0)))
	if time < start:
		return _between(low, struck, pow((time - spring) / maxf(start - spring, 1.0), 1.2))
	if time <= end:
		return struck
	var land: float = minf(end + maxf(9.0, ceilf(far * 1.5 / PACE)), total)
	if time < land:
		# Slow to fold at first: the hop is still bringing him down.
		return _between(struck, low, smoothstep(0.0, 1.0, pow((time - end) / (land - end), 1.9)))
	return _between(low, ready, smoothstep(0.0, 1.0, (time - land) / maxf(total - land, 1.0)))


# Both feet into them, leaning back, the staff trailing behind.
static func _stamp(ready: Dictionary, target: Vector3) -> Dictionary:
	var ahead: float = maxf(target.x - 0.66, 0.0)
	return ready.merged({"gather": Vector3(-0.4, 0.9, 0.2), "drive": ahead, "hip": target.y - 0.06,
			"lean": -0.75, "glance": 0.0, "hand": Vector3(ahead - 0.3, target.y + 0.12, 0.34),
			"dir": Vector3(-0.85, 0.45, 0.2).normalized(), "grip": -0.1, "grip2": 0.25, "free": 1.0,
			"claw": Vector3(ahead - 0.45, target.y + 0.55, -0.45), "tail": Vector3(-0.4, 0.0, 0.6),
			"feet": [target + Vector3(-0.06, 0.0, -0.09), target + Vector3(-0.06, 0.0, 0.09)]}, true)


# Down on his back and in feet first, the staff held up out of the way.
static func _slide(ready: Dictionary, target: Vector3) -> Dictionary:
	var ahead: float = maxf(target.x - 0.68, 0.0)
	return ready.merged({"gather": Vector3(-0.3, 0.9, 0.2), "drive": ahead, "hip": 0.24,
			"lean": -0.95, "glance": 0.0, "hand": Vector3(ahead - 0.3, 0.55, 0.36),
			"dir": Vector3(-0.5, 0.8, 0.2).normalized(), "grip": -0.1, "grip2": 0.25, "free": 1.0,
			"claw": Vector3(ahead - 0.5, 0.35, -0.45), "tail": Vector3(0.1, 0.5, 0.4),
			"feet": [Vector3(ahead + 0.34, 0.05, -0.2), target + Vector3(-0.06, 0.0, 0.0)]}, true)


static func _between(from: Dictionary, to: Dictionary, part: float) -> Dictionary:
	var pose: Dictionary = to.duplicate()
	for key: String in ["grip", "grip2", "free", "hip", "drive", "sway", "lean", "yaw", "twist",
			"look", "recline", "tilt", "glance"]:
		pose[key] = lerpf(from.get(key, 0.0), to.get(key, 0.0), part)
	for key: String in ["hand", "claw", "tail"]:
		pose[key] = (from[key] as Vector3).lerp(to[key], part)
	var one: Vector3 = (from.dir as Vector3).normalized()
	var two: Vector3 = (to.dir as Vector3).normalized()
	pose.dir = one.slerp(two, part) if one.dot(two) > -0.999 else two
	pose.feet = [(from.feet[0] as Vector3).lerp(to.feet[0], part),
			(from.feet[1] as Vector3).lerp(to.feet[1], part)]
	return pose
