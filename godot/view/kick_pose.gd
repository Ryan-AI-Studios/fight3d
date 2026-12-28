# Kicks, one outline for each kind: chambered in the wind-up, then struck. Feet
# are places in the body's space, which the legs reach for, so each kick
# reaches the level its name says. See attack_pose.gd for the other keys.
#
# feet: where each ankle goes. kneeup turns the knees from where the hips would
# fold them to straight up, and toe points the trailing foot down.
# twist turns the hips, tilt leans the trunk sideways, drive moves the hips
# forward, and balance brings the free hand to off_hand. Leg 1 kicks.
extends RefCounted

## The figures below are for a fighter this tall, in meters.
const TALL: float = 1.75


## time is the attack tick minus one, plus the fraction toward the next tick.
## base overrides the stance the kick leaves from and returns to, and chest is
## what a kick in the air points at, both in this fighter's own meters.
static func at(move: Dictionary, time: float, height: float, guard: Dictionary,
		base: Dictionary = {}, chest: Vector3 = Vector3.INF) -> Dictionary:
	var scale: float = height / TALL
	var start: float = float(move.start) - 1.0
	var end: float = start + float(move.live)
	var swing: float = maxf(start - 5.0, floorf(start * 0.5))
	var ready: Dictionary = _ready_stance(guard)
	if not base.is_empty():
		ready.merge({"hip": float(base.hip) / scale, "lean": base.lean, "feet":
				[(base.feet[0] as Vector3) / scale, (base.feet[1] as Vector3) / scale]}, true)
	var keys: Array = _keys(move, ready)
	if move.direction == "air":
		_point(keys, (chest if chest != Vector3.INF else Vector3(1.2, 1.22, 0.0)) / scale)
	# A low kick drops at once: it is under a high attack from early on.
	var drop: float = minf(swing, 6.0) if move.height == "low" else swing
	var rest: float = maxf(float(move.total) - end, 1.0)
	var track: Array = [[0.0, ready]]
	if _is_sweep(move):
		track.append_array(_sweep_in(ready, keys[0], swing))
		track.append_array([[start, keys[1]], [end, keys[2]]])
		track.append_array(_sweep_out(ready, keys[2], end, rest))
	else:
		track.append_array([[drop, keys[0]], [swing, keys[0]], [start, keys[1]], [end, keys[2]]])
		track.append_array(_recovery(move, ready, keys, end, rest))
	return _sized(_along(track, time), scale)


static func _along(track: Array, time: float) -> Dictionary:
	for i: int in range(1, track.size()):
		if time < float(track[i][0]):
			var from: float = track[i - 1][0]
			return _mix(track[i - 1][1], track[i][1],
					clampf((time - from) / maxf(float(track[i][0]) - from, 0.001), 0.0, 1.0))
	return (track.back()[1] as Dictionary).duplicate()


# The way back after the live ticks, which never plays a high kick in reverse.
static func _recovery(move: Dictionary, ready: Dictionary, keys: Array, end: float,
		rest: float) -> Array:
	var held: Array = [end + rest * 0.05, keys[2]]
	var last: float = end + rest
	match [String(move.height), String(move.direction)]:
		["high", "away"]:
			# Carries on round and comes down in front, finishing the turn.
			var through: Dictionary = _make(keys[2], {"hip": 0.81, "lean": 0.2, "twist": 4.7,
					"feet": [Vector3(0.0, 0.031, 0.1), Vector3(0.42, 0.65, 0.25)],
					"hand": Vector3(0.1, 1.1, 0.45), "blade": Vector3(0.0, 0.9, 0.45)})
			return [held, [end + rest * 0.45, through], [last, _make(ready, {"twist": TAU})]]
		["high", _]:
			# Carries on across the body, folding the knee as it falls.
			var across: Dictionary = _make(keys[2], {"lean": -0.15, "tilt": -0.1, "twist": 0.9,
					"feet": [Vector3(-0.02, 0.031, -0.06), Vector3(0.42, 0.75, -0.22)],
					"hand": Vector3(0.1, 1.1, 0.4), "blade": Vector3(-0.5, 0.6, 0.4)})
			return [held, [end + rest * 0.4, across], [last, ready]]
	return [held, [end + rest * 0.55, keys[0]], [last, ready]]


static func _is_sweep(move: Dictionary) -> bool:
	return move.height == "low" and move.direction != "run"


# Shoulders first, then the body folds down onto one hand, and only then does
# the leg go out behind to come round.
static func _sweep_in(ready: Dictionary, wound: Dictionary, swing: float) -> Array:
	var turned: Dictionary = _make(ready, {"yaw": 0.6, "hip": 0.68, "lean": 0.35,
			"hand": wound.hand, "blade": wound.blade})
	var folded: Dictionary = _make(wound, {"feet": [wound.feet[0], Vector3(-0.32, 0.05, 0.25)]})
	folded.erase("sweep")
	return [[2.0, turned], [minf(swing - 2.0, 7.0), folded], [swing, wound]]


# The leg carries on the way it was going, slows, folds in under the hips and
# the fighter rises.
static func _sweep_out(ready: Dictionary, done: Dictionary, end: float, rest: float) -> Array:
	var on: Dictionary = _make(done, {"sweep": -0.75, "yaw": 1.05,
			"feet": [done.feet[0], _on_arc(-0.75)]})
	var drawn: Dictionary = _make(done, {"hip": 0.44, "lean": 0.85, "balance": 0.6,
			"feet": [Vector3(0.3, 0.031, -0.22), Vector3(0.14, 0.24, -0.15)]})
	drawn.erase("sweep")
	var tucked: Dictionary = _make(drawn, {"hip": 0.55, "lean": 0.5, "yaw": 0.5, "balance": 0.0,
			"kneeup": 0.5, "feet": [Vector3(0.18, 0.031, -0.16), Vector3(0.0, 0.1, 0.07)]})
	return [[end + rest * 0.2, on], [end + rest * 0.42, drawn], [end + rest * 0.65, tucked],
			[end + rest, ready]]


# Turns the struck leg of a kick in the air toward a point, from level with the
# hips to steeply down.
static func _point(keys: Array, chest: Vector3) -> void:
	var struck: Dictionary = keys[1]
	var hip := Vector3(float(struck.drive), float(struck.hip), 0.105)
	var pitch: float = clampf(atan2(chest.y - hip.y, maxf(chest.x - hip.x, 0.1)), -1.3, 0.0)
	struck.feet = [struck.feet[0], hip + Vector3(cos(pitch), sin(pitch), 0.0) * 0.79]


static func _ready_stance(guard: Dictionary) -> Dictionary:
	var pose: Dictionary = guard.duplicate()
	pose.merge({"feet": [Vector3(0.06, 0.031, -0.105), Vector3(-0.18, 0.031, 0.105)], "twist": 0.0, "tilt": 0.0, "drive": 0.0,
			"balance": 0.0, "off_hand": guard.hand, "kneeup": 0.0, "toe": 0.0})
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
			"feet": [Vector3(0.0, 0.031, -0.08), Vector3(0.2, 1.05, 0.38)], "hand": Vector3(0.1, 1.15, -0.3),
			"blade": Vector3(0.2, 0.9, -0.4)})
	var struck: Dictionary = _make(wound, {"hip": 0.83, "lean": -0.45, "tilt": -0.25, "twist": 1.2,
			"feet": [Vector3(-0.02, 0.031, -0.06), Vector3(0.52, 1.42, 0.05)], "hand": Vector3(-0.15, 1.0, 0.38),
			"blade": Vector3(-0.8, -0.2, 0.3)})
	return [wound, struck, struck]


# Turned away to begin with, before the heel travels up and behind.
static func _back_heel(ready: Dictionary) -> Array:
	var away := Vector3(-1.0, 0.0, 0.0)
	var wound: Dictionary = _make(ready, {"hip": 0.8, "lean": 0.2, "twist": 2.7,
			"feet": [Vector3(0.0, 0.031, 0.1), Vector3(-0.25, 0.5, -0.15)], "hand": Vector3(-0.35, 1.1, 0.1),
			"blade": Vector3(-0.3, 0.9, 0.2)})
	var struck: Dictionary = _make(wound, {"hip": 0.83, "lean": 0.6, "twist": 3.05,
			"feet": [Vector3(-0.02, 0.031, 0.1), Vector3(0.5, 1.42, -0.08)], "hand": Vector3(-0.55, 0.95, 0.05),
			"blade": Vector3(-0.9, -0.3, 0.2)})
	return [wound, struck, struck]


# A push: folded up high first, then driven into the belly, standing tall.
static func _push_kick(ready: Dictionary) -> Array:
	var wound: Dictionary = _make(ready, {"hip": 0.8, "lean": 0.08,
			"feet": [Vector3(-0.02, 0.031, -0.1), Vector3(0.18, 0.72, 0.1)], "hand": Vector3(0.12, 1.05, -0.28),
			"blade": Vector3(0.3, 0.95, -0.1)})
	var struck: Dictionary = _make(wound, {"hip": 0.82, "lean": 0.12, "drive": 0.16,
			"feet": [Vector3(0.02, 0.031, -0.1), Vector3(0.95, 1.0, 0.1)]})
	return [wound, struck, struck]


# Sit deep on one leg, chest folded over its knee, and draw the other, straight,
# round the floor.
static func _sweep(ready: Dictionary) -> Array:
	var poses: Array = []
	for angle: float in [2.2, 0.45, -0.35]:
		poses.append(_make(ready, {"sweep": angle, "kneeup": 1.0, "hip": 0.4, "lean": 1.05,
				"tilt": -0.2, "yaw": 0.9, "balance": 1.0, "off_hand": Vector3(0.42, 0.07, -0.4),
				# The sitting leg's foot is ahead of the hip and its knee stands up.
				"feet": [Vector3(0.36, 0.031, -0.22), _on_arc(angle)],
				"hand": Vector3(-0.2, 0.62, 0.38), "blade": Vector3(-0.8, 0.3, 0.45)}))
	return poses


# A straight leg's ankle skimming the floor, angle turned from the front to the
# kicking side.
static func _on_arc(angle: float) -> Vector3:
	return Vector3(cos(angle) * 0.741, 0.085, 0.105 + sin(angle) * 0.741)


# Feet first along the floor, lying back.
static func _slide(ready: Dictionary) -> Array:
	var wound: Dictionary = _make(ready, {"hip": 0.38, "lean": -0.68, "kneeup": 0.8,
			"feet": [Vector3(0.08, 0.05, -0.2), Vector3(0.6, 0.15, 0.1)], "hand": Vector3(0.15, 0.85, 0.35),
			"blade": Vector3(0.3, 0.9, 0.2)})
	var struck: Dictionary = _make(wound, {"hip": 0.28, "lean": -0.85, "balance": 1.0,
			"off_hand": Vector3(-0.5, 0.1, -0.3),
			"feet": [Vector3(0.18, 0.08, -0.2), Vector3(0.79, 0.09, 0.1)], "hand": Vector3(0.15, 0.6, 0.35),
			"blade": Vector3(0.6, 0.7, 0.2)})
	return [wound, struck, struck]


# Off the ground: the knee driven up past the hips with its foot drawn in under
# it, the trunk upright, and the other leg hanging long with its toes down.
static func _flying_knee(ready: Dictionary) -> Array:
	var wound: Dictionary = _make(ready, {"hip": 0.7, "lean": 0.35,
			"feet": [Vector3(-0.14, 0.031, -0.1), Vector3(0.02, 0.031, 0.1)],
			"hand": Vector3(-0.1, 0.85, 0.35), "blade": Vector3(-0.8, -0.2, 0.3)})
	var struck: Dictionary = _make(wound, {"hip": 0.79, "lean": 0.0, "drive": 0.18, "toe": 1.0,
			"feet": [Vector3(-0.1, 0.031, -0.1), Vector3(0.43, 0.565, 0.1)],
			"hand": Vector3(-0.2, 1.15, 0.4), "blade": Vector3(-0.6, 0.8, 0.2)})
	return [wound, struck, struck]


# In the air: one leg tucked under, the other thrust down and forward.
static func _air_kick(ready: Dictionary) -> Array:
	var wound: Dictionary = _make(ready, {"hip": 0.85, "lean": 0.0,
			"feet": [Vector3(-0.2, 0.45, -0.1), Vector3(0.1, 0.75, 0.1)]})
	var struck: Dictionary = _make(wound, {"lean": -0.25,
			"feet": [Vector3(-0.2, 0.5, -0.1), Vector3(0.73, 0.9, 0.1)]})
	return [wound, struck, struck]


static func _mix(from: Dictionary, to: Dictionary, part: float) -> Dictionary:
	var pose: Dictionary = from.duplicate()
	for key: String in ["hand", "off_hand"]:
		pose[key] = (from[key] as Vector3).lerp(to[key], part)
	for key: String in ["length", "hip", "lean", "yaw", "twist", "tilt", "drive", "balance", "kneeup", "toe"]:
		pose[key] = lerpf(from[key], to[key], part)
	pose.feet = [(from.feet[0] as Vector3).lerp(to.feet[0], part),
			_swung(from, to, pose, part)]
	# A sweep goes round its arc, not straight across it.
	if from.has("sweep") and to.has("sweep"):
		pose.sweep = lerpf(from.sweep, to.sweep, part)
		pose.feet[1] = _on_arc(pose.sweep)
	pose.blade = _turned(from.blade, to.blade, part)
	return pose


# The kicking foot goes round the hip, never straight through it, so the leg
# does not fold up on itself on the way.
static func _swung(from: Dictionary, to: Dictionary, pose: Dictionary, part: float) -> Vector3:
	var out: Vector3 = (from.feet[1] as Vector3) - _joint(from)
	var back: Vector3 = (to.feet[1] as Vector3) - _joint(to)
	var foot: Vector3 = _joint(pose) + _turned(out, back, part) * lerpf(out.length(), back.length(), part)
	foot.y = maxf(foot.y, 0.031)
	return foot


static func _joint(pose: Dictionary) -> Vector3:
	return Vector3(pose.drive, pose.hip, 0.105)


static func _turned(from: Vector3, to: Vector3, part: float) -> Vector3:
	var start: Vector3 = from.normalized()
	var end: Vector3 = to.normalized()
	var axis: Vector3 = start.cross(end)
	if axis.length() < 0.001:
		axis = Vector3.UP if absf(start.y) < 0.9 else Vector3.RIGHT
	return start.rotated(axis.normalized(), start.angle_to(end) * part)


static func _sized(pose: Dictionary, scale: float) -> Dictionary:
	var sized: Dictionary = pose.duplicate()
	for key: String in ["hand", "off_hand"]:
		sized[key] = (pose[key] as Vector3) * scale
	sized.hip = float(pose.hip) * scale
	sized.drive = float(pose.drive) * scale
	sized.feet = [(pose.feet[0] as Vector3) * scale, (pose.feet[1] as Vector3) * scale]
	return sized
