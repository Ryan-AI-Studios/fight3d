# His attacks that are not struck from his feet: the roll into the shoulder, the
# stamp with both feet, the vault over his staff and the slide.
extends RefCounted


## The most the hips are meant to travel in one tick, in meters.
const PACE: float = 0.08

## ready is the guard with the right palm as hand, target where the blow lands.
static func at(stunt: String, move: Dictionary, time: float, ready: Dictionary,
		target: Vector3) -> Dictionary:
	var start: float = float(move.start) - 1.0
	var end: float = start + float(move.live) - 1.0
	var total: float = maxf(float(move.total), end + 1.0)
	match stunt:
		"roll":
			return _roll(time, start, end, total, ready, target)
		"stamp":
			return _leap(time, start, end, total, ready, _stamp(ready, target))
		"slide":
			return _leap(time, start, end, total, ready, _slide(ready, target))
	return _leap(time, start, end, total, ready, _vault(ready, target))


# A slow crouch, a dive that leads with the shoulder, and on over to his feet.
static func _roll(time: float, start: float, end: float, total: float, ready: Dictionary,
		target: Vector3) -> Dictionary:
	var low: Dictionary = ready.merged({"hip": 0.36, "lean": 0.95, "glance": 0.9,
			"hand": Vector3(0.12, 0.62, 0.3), "dir": Vector3(0.05, 0.05, -1.0), "grip": 0.24,
			"grip2": -0.24, "tail": Vector3(0.8, 0.0, 1.6),
			# Drawn in where the curled legs will have them.
			"feet": [Vector3(0.1, 0.11, -0.09), Vector3(0.1, 0.11, 0.09)]}, true)
	var strike := Vector2(maxf(target.x - 0.4, 0.0), clampf(target.y - 0.1, 0.6, 0.95))
	var dive: float = start - clampf(ceilf(strike.x / PACE), 7.0, start - 2.0)
	if time < dive:
		return _between(ready, low, smoothstep(0.0, 1.0, time / maxf(dive * 0.8, 1.0)))
	var over: float = maxf(total - 4.0, end + 1.0)
	if time >= over:
		var curled: Dictionary = low.merged({"hip": 0.41}, true)
		return _between(curled, ready, smoothstep(0.0, 1.0, (time - over) / maxf(total - over, 1.0)))
	var pose: Dictionary = low.duplicate()
	pose.erase("feet")
	# Curled about the hips, which sit near the middle it turns on.
	pose.hip = 0.68
	var aside: float = 0.0
	var turn: float
	var middle: Vector2
	if time < start:
		var part: float = pow((time - dive) / maxf(start - dive, 1.0), 1.2)
		turn = -0.6 * part
		middle = Vector2(0.0, 0.46).lerp(strike, part)
		aside = part
	elif time <= end:
		var part: float = (time - start) / maxf(end - start, 1.0)
		turn = -0.6 - 0.4 * part
		middle = strike + Vector2(0.08 * part, 0.0)
		aside = 1.0
	else:
		var part: float = (time - end) / maxf(over - end, 1.0)
		turn = lerpf(-1.0, -TAU, part)
		middle = (strike + Vector2(0.08, 0.0)).lerp(Vector2(0.0, 0.5), part)
		aside = 1.0 - part
	pose.turn = turn
	# High enough that his head, curled forward of him, clears the floor.
	pose.middle = Vector3(middle.x, maxf(middle.y, 0.14 - 0.65 * cos(turn - float(pose.lean))),
			target.z * aside)
	pose.legs = [Vector2(1.5, -2.3), Vector2(1.2, -2.2)]
	return pose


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


# The staff's end planted and both feet swung past it.
static func _vault(ready: Dictionary, target: Vector3) -> Dictionary:
	var foot: float = maxf(target.x - 0.95, 0.0)
	var dir := Vector3(-0.12, -1.0, 0.0).normalized()
	var high: float = clampf(target.y + 0.3, 1.0, 1.5)
	# The right hand so far up that the lower end is on the floor.
	var hand := Vector3(foot + 0.1, high, 0.12)
	return ready.merged({"gather": Vector3(0.6, -0.6, 0.1).normalized(), "drive": foot + 0.3,
			"hip": target.y + 0.06, "lean": -0.85, "glance": 0.0, "hand": hand, "dir": dir,
			"grip": clampf(0.99 - high, -0.6, 0.3), "grip2": -0.3, "free": 0.0,
			"tail": Vector3(0.2, 0.0, 0.8),
			"feet": [target + Vector3(-0.05, 0.02, -0.1), target + Vector3(-0.05, -0.02, 0.1)]}, true)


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
