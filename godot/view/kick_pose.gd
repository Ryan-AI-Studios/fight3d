# Kicks, one outline for each kind: chambered in the wind-up, then struck. Feet
# are places in the body's space, which the legs reach for, so each kick
# reaches the level its name says. See attack_pose.gd for the other keys.
#
# feet and knees: where each ankle goes and which way its knee points.
# twist turns the hips, tilt leans the trunk sideways, drive moves the hips
# forward, and balance brings the free hand to off_hand. Leg 1 kicks.
extends RefCounted

## The figures below are for a fighter this tall, in meters.
const TALL: float = 1.75
const AHEAD: Vector3 = Vector3(1.0, 0.0, 0.0)


## time is the attack tick minus one, plus the fraction toward the next tick.
static func at(move: Dictionary, time: float, height: float, guard: Dictionary) -> Dictionary:
	var start: float = float(move.start) - 1.0
	var end: float = start + float(move.live)
	var swing: float = maxf(start - 3.0, 0.0)
	var ready: Dictionary = _ready_stance(guard)
	var keys: Array = _keys(move, ready)
	var wound: Dictionary = keys[0]
	var struck: Dictionary = keys[1]
	var pose: Dictionary
	if time < swing:
		# A low kick drops at once: it is under a high attack from early on.
		var quick: float = 0.3 if move.height == "low" else 0.55
		pose = _mix(ready, wound, clampf(time / maxf(swing * quick, 1.0), 0.0, 1.0))
	elif time < start:
		pose = _mix(wound, struck, (time - swing) / maxf(start - swing, 1.0))
	elif time < end:
		# A sweep goes on moving through its live ticks.
		pose = _mix(struck, keys[2], (time - start) / maxf(end - start, 1.0))
	else:
		var back: float = clampf((time - end) / maxf(float(move.total) - end, 1.0), 0.0, 1.0)
		if back < 0.55:
			pose = _mix(keys[2], wound, smoothstep(0.15, 0.55, back))
		else:
			pose = _mix(wound, ready, smoothstep(0.55, 1.0, back))
	return _sized(pose, height / TALL)


static func _ready_stance(guard: Dictionary) -> Dictionary:
	var pose: Dictionary = guard.duplicate()
	pose.merge({"feet": [Vector3(0.06, 0.031, -0.105), Vector3(-0.18, 0.031, 0.105)],
			"knees": [AHEAD, AHEAD], "twist": 0.0, "tilt": 0.0, "drive": 0.0,
			"balance": 0.0, "off_hand": guard.hand})
	return pose


static func _make(from: Dictionary, changes: Dictionary) -> Dictionary:
	var pose: Dictionary = from.duplicate()
	pose.merge(changes, true)
	return pose


# The wind-up, the strike and the end of the strike.
static func _keys(move: Dictionary, ready: Dictionary) -> Array:
	match [String(move.height), String(move.direction)]:
		["high", "away"]:
			return _back_heel(ready)
		["high", _]:
			return _heel(ready)
		["mid", "up"]:
			return _flying_knee(ready)
		["mid", "air"]:
			return _air_kick(ready)
		["mid", _]:
			return _push_kick(ready)
		["low", "run"]:
			return _slide(ready)
	return _sweep(ready)


# Round to head height: the hips turn over and the trunk leans far away.
static func _heel(ready: Dictionary) -> Array:
	var wound: Dictionary = _make(ready, {"hip": 0.81, "lean": -0.3, "tilt": -0.35, "twist": 0.5,
			"feet": [Vector3(0.0, 0.031, -0.08), Vector3(0.16, 1.05, 0.42)],
			"knees": [AHEAD, Vector3(0.5, 0.8, 0.5)], "hand": Vector3(0.1, 1.15, -0.3),
			"blade": Vector3(0.2, 0.9, -0.4)})
	var struck: Dictionary = _make(wound, {"hip": 0.83, "lean": -0.7, "tilt": -0.3, "twist": 1.2,
			"feet": [Vector3(-0.02, 0.031, -0.06), Vector3(0.42, 1.55, 0.05)],
			"knees": [AHEAD, Vector3(0.0, 0.2, 1.0)], "hand": Vector3(-0.15, 1.0, 0.38),
			"blade": Vector3(-0.8, -0.2, 0.3)})
	return [wound, struck, struck]


# Turned away to begin with, before the heel travels up and behind.
static func _back_heel(ready: Dictionary) -> Array:
	var away := Vector3(-1.0, 0.0, 0.0)
	var wound: Dictionary = _make(ready, {"hip": 0.8, "lean": 0.2, "twist": 2.7,
			"feet": [Vector3(0.0, 0.031, 0.1), Vector3(-0.12, 0.55, -0.2)],
			"knees": [away, Vector3(-0.7, 0.6, 0.0)], "hand": Vector3(-0.35, 1.1, 0.1),
			"blade": Vector3(-0.3, 0.9, 0.2)})
	var struck: Dictionary = _make(wound, {"hip": 0.83, "lean": 0.85, "twist": 3.05,
			"feet": [Vector3(-0.02, 0.031, 0.1), Vector3(0.38, 1.55, -0.08)],
			"knees": [away, Vector3(0.3, -1.0, 0.0)], "hand": Vector3(-0.55, 0.95, 0.05),
			"blade": Vector3(-0.9, -0.3, 0.2)})
	return [wound, struck, struck]


# Knee to the chest, then straight out at the belly with the trunk upright.
static func _push_kick(ready: Dictionary) -> Array:
	var wound: Dictionary = _make(ready, {"hip": 0.8, "lean": 0.08,
			"feet": [Vector3(-0.02, 0.031, -0.1), Vector3(0.18, 0.72, 0.1)],
			"knees": [AHEAD, Vector3(0.6, 0.9, 0.0)], "hand": Vector3(0.12, 1.05, -0.28),
			"blade": Vector3(0.3, 0.95, -0.1)})
	var struck: Dictionary = _make(wound, {"hip": 0.82, "lean": 0.12, "drive": 0.16,
			"feet": [Vector3(0.02, 0.031, -0.1), Vector3(0.95, 1.0, 0.1)],
			"knees": [AHEAD, Vector3(0.0, 1.0, 0.0)]})
	return [wound, struck, struck]


# Sit deep on one leg and draw the other, straight, round the floor.
static func _sweep(ready: Dictionary) -> Array:
	var poses: Array = []
	for angle: float in [2.2, 0.45, -0.35]:
		poses.append(_make(ready, {"sweep": angle, "hip": 0.4, "lean": 0.8, "yaw": 0.9, "balance": 1.0,
				"off_hand": Vector3(0.22, 0.12, -0.42),
				# The sitting leg's foot is ahead of the hip and its knee stands up.
				"feet": [Vector3(0.36, 0.031, -0.22), _on_arc(angle)],
				"knees": [Vector3.UP, Vector3.UP], "hand": Vector3(-0.2, 0.62, 0.35),
				"blade": Vector3(-0.8, 0.3, 0.4)}))
	return poses


# A straight leg's ankle skimming the floor, angle turned from the front to the
# kicking side.
static func _on_arc(angle: float) -> Vector3:
	return Vector3(cos(angle) * 0.741, 0.085, 0.105 + sin(angle) * 0.741)


# Feet first along the floor, lying back.
static func _slide(ready: Dictionary) -> Array:
	var wound: Dictionary = _make(ready, {"hip": 0.42, "lean": -0.65,
			"feet": [Vector3(-0.15, 0.06, -0.15), Vector3(0.6, 0.15, 0.1)],
			"knees": [Vector3(0.5, 1.0, 0.0), Vector3.UP], "hand": Vector3(0.15, 0.85, 0.35),
			"blade": Vector3(0.3, 0.9, 0.2)})
	var struck: Dictionary = _make(wound, {"hip": 0.28, "lean": -0.85, "balance": 1.0,
			"off_hand": Vector3(-0.5, 0.1, -0.3),
			"feet": [Vector3(0.18, 0.08, -0.2), Vector3(0.79, 0.09, 0.1)],
			"knees": [Vector3(0.2, 1.0, -0.3), Vector3.UP], "hand": Vector3(0.15, 0.6, 0.35),
			"blade": Vector3(0.6, 0.7, 0.2)})
	return [wound, struck, struck]


# Off the ground behind a knee driven forward and up.
static func _flying_knee(ready: Dictionary) -> Array:
	var wound: Dictionary = _make(ready, {"hip": 0.7, "lean": 0.35,
			"feet": [Vector3(-0.14, 0.031, -0.1), Vector3(0.02, 0.031, 0.1)],
			"hand": Vector3(-0.1, 0.85, 0.35), "blade": Vector3(-0.8, -0.2, 0.3)})
	var struck: Dictionary = _make(wound, {"hip": 0.86, "lean": -0.15, "drive": 0.15,
			"feet": [Vector3(-0.38, 0.28, -0.1), Vector3(0.14, 0.55, 0.1)],
			"knees": [AHEAD, Vector3(1.0, 0.6, 0.0)], "hand": Vector3(-0.2, 1.2, 0.4),
			"blade": Vector3(-0.6, 0.8, 0.2)})
	return [wound, struck, struck]


# In the air: one leg tucked under, the other thrust down and forward.
static func _air_kick(ready: Dictionary) -> Array:
	var wound: Dictionary = _make(ready, {"hip": 0.85, "lean": 0.0,
			"feet": [Vector3(-0.2, 0.45, -0.1), Vector3(0.1, 0.75, 0.1)],
			"knees": [AHEAD, Vector3(1.0, 0.7, 0.0)]})
	var struck: Dictionary = _make(wound, {"lean": -0.25,
			"feet": [Vector3(-0.2, 0.5, -0.1), Vector3(0.73, 0.9, 0.1)],
			"knees": [AHEAD, Vector3.UP]})
	return [wound, struck, struck]


static func _mix(from: Dictionary, to: Dictionary, part: float) -> Dictionary:
	var pose: Dictionary = from.duplicate()
	for key: String in ["hand", "off_hand"]:
		pose[key] = (from[key] as Vector3).lerp(to[key], part)
	for key: String in ["length", "hip", "lean", "yaw", "twist", "tilt", "drive", "balance"]:
		pose[key] = lerpf(from[key], to[key], part)
	for key: String in ["feet", "knees"]:
		pose[key] = [(from[key][0] as Vector3).lerp(to[key][0], part),
				(from[key][1] as Vector3).lerp(to[key][1], part)]
	# A sweep goes round its arc, not straight across it.
	if from.has("sweep") and to.has("sweep"):
		pose.sweep = lerpf(from.sweep, to.sweep, part)
		pose.feet[1] = _on_arc(pose.sweep)
	pose.blade = _turned(from.blade, to.blade, part)
	return pose


static func _turned(from: Vector3, to: Vector3, part: float) -> Vector3:
	var start: Vector3 = from.normalized()
	var end: Vector3 = to.normalized()
	var axis: Vector3 = start.cross(end)
	if axis.length() < 0.001:
		axis = start.cross(Vector3.UP if absf(start.y) < 0.9 else Vector3.RIGHT)
	return start.rotated(axis.normalized(), start.angle_to(end) * part)


static func _sized(pose: Dictionary, scale: float) -> Dictionary:
	var sized: Dictionary = pose.duplicate()
	for key: String in ["hand", "off_hand"]:
		sized[key] = (pose[key] as Vector3) * scale
	sized.hip = float(pose.hip) * scale
	sized.drive = float(pose.drive) * scale
	sized.feet = [(pose.feet[0] as Vector3) * scale, (pose.feet[1] as Vector3) * scale]
	return sized
