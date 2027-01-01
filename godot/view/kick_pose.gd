# Kicks, one outline for each kind: chambered in the wind-up, then struck. Feet
# are places in the body's space, which the legs reach for, so each kick
# reaches the level its name says. See attack_pose.gd for the other keys.
#
# feet: where each ankle goes. kneeup turns the knees from where the hips would
# fold them to straight up, and toe points the trailing foot down.
# twist turns the hips, tilt leans the trunk sideways, recline tips it straight
# back, drive moves the hips forward and sway to the kicking side, pivot and
# turn1 turn the standing and kicking feet, look turns the head back to the
# opponent, and balance brings the free hand to off_hand. Leg 1 kicks.
extends RefCounted

## The figures below are for a fighter this tall, in meters.
const TALL: float = 1.75
## The fewest ticks over which a kick steps in to its opponent.
const STEPPING: float = 15.0

const KickSweep := preload("res://view/kick_sweep.gd")
const KickAir := preload("res://view/kick_air.gd")
const Units := preload("res://view/units.gd")
const ReachIn := preload("res://view/reach_in.gd")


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
	var rest: float = maxf(float(move.total) - end, 1.0)
	var track: Array
	if _is_sweep(move):
		# A low kick drops at once: it is under a high attack from early on.
		track = KickSweep.track(ready, swing, start, end, rest)
	elif move.height == "mid" and move.direction == "up":
		track = KickAir.flying_knee(ready, chest / scale if chest != Vector3.INF else chest,
				start, end, rest, ReachIn.then(move, chest, time, start) / scale,
				ReachIn.can(move, ReachIn.then(move, chest, time, start)))
	elif move.height == "mid" and move.direction == "air":
		var aim: Vector3 = chest if chest != Vector3.INF else Vector3(1.2, 1.22, 0.0)
		track = KickAir.air_kick(ready, aim / scale, start, end, rest)
	else:
		var keys: Array = _keys(move, ready)
		var drop: float = minf(swing, 6.0) if move.height == "low" else swing
		track = [[0.0, ready], [drop, keys[0]], [swing, keys[0]], [start, keys[1]], [end, keys[2]]]
		track.append_array(_recovery(move, ready, keys, end, rest))
	var pose: Dictionary = _sized(_along(track, time), scale)
	# The flying knee aims itself.
	if chest != Vector3.INF and not (move.height == "mid" and move.direction == "up"):
		_reach_for(pose, _sized(_along(track, start), scale), _contact(move, height, chest),
				chest, move, time, swing, start, end, rest)
	return pose


static func _contact(move: Dictionary, height: float, chest: Vector3) -> Vector3:
	return (load("res://view/attack_pose.gd") as GDScript).call("contact", move, height, chest)


# Steps or leans the whole kick in, or draws the leg up short, so that the foot is
# on the opponent for the live ticks. It comes on with the strike, not in the
# wind-up, and only for an opponent within reach.
static func _reach_for(pose: Dictionary, struck: Dictionary, at: Vector3, chest: Vector3,
		move: Dictionary, time: float, swing: float, start: float, end: float, rest: float) -> void:
	# A step takes its time, however late the leg goes out.
	var from: float = maxf(minf(swing, start - STEPPING), 0.0)
	var weight: float = clampf((time - from) / maxf(start - from, 1.0), 0.0, 1.0)
	if time > end - 1.0:
		weight = 1.0 - clampf((time - end + 1.0) / maxf(rest * 0.9, 1.0), 0.0, 1.0)
	weight *= clampf((float(move.reach) / Units.METER + 1.0 - chest.x) / 0.6, 0.0, 1.0)
	# Past the usual aim the leg straightens first, and then the body goes.
	var more: float = ReachIn.past(move, chest, at.x)
	# The straightened leg and the lower foot come in the last two ticks, so that
	# until then it goes by its usual way, clear of his head.
	var late: float = weight * clampf((time - start + 2.0) / 2.0, 0.0, 1.0)
	var leg: float = minf(more, ReachIn.LEG) * late
	var longest: float = 0.65 if move.direction == "air" else 0.82
	var want: float = at.x - 0.1 - (struck.feet[1] as Vector3).x
	var usual: float = clampf(want, -0.55, longest)
	var by: float = ReachIn.step(usual, more - minf(more, ReachIn.LEG), start - from) * weight
	# A slide or an air kick sent farther is there before its last ticks, which are
	# full already.
	var soon: float = weight if time > end - 1.0 else clampf(time / maxf(start - 3.0, 1.0), 0.0, 1.0)
	by += clampf(want - longest, 0.0, ReachIn.cut(move, chest)) * soon
	# The carry of an air kick begun farther off starts earlier, and lifts the foot
	# on the way so that it goes over his head and not through it. Near, it is late.
	var carry: float = ReachIn.carried(move, chest, (struck.feet[1] as Vector3).x + usual) * weight
	var off: float = Vector2(chest.x, chest.z).length()
	var ticks: float = clampf(2.0 + (off - 0.9) * 10.0, 2.0, ReachIn.CARRY)
	by += carry * clampf((time - start + ticks) / ticks, 0.0, 1.0)
	var over: float = clampf((off - 0.95) / 0.1, 0.0, 1.0) * minf(carry / 0.1, 1.0) * ReachIn.LIFT * clampf(1.0 - absf(time - start + 2.0) / 2.0, 0.0, 1.0)
	var foot := Vector3(by, 0.0, 0.0)
	var down: float = ReachIn.drop(move, chest) * (late - ReachIn.OVER * maxf(1.0 - absf(time - start + 1.0), 0.0))
	pose.feet = [pose.feet[0], (pose.feet[1] as Vector3) + Vector3(leg, down + over, 0.0)]
	if by < 0.0:
		pose.feet = [pose.feet[0], (pose.feet[1] as Vector3) + foot]
		pose.drive = float(pose.drive) + by * 0.35
		return
	pose.feet = [(pose.feet[0] as Vector3) + foot * 0.8, (pose.feet[1] as Vector3) + foot]
	pose.drive = float(pose.drive) + by
	pose.hand = (pose.hand as Vector3) + foot
	pose.off_hand = (pose.off_hand as Vector3) + foot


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


static func _ready_stance(guard: Dictionary) -> Dictionary:
	var pose: Dictionary = guard.duplicate()
	pose.merge({"feet": [Vector3(0.06, 0.031, -0.105), Vector3(-0.18, 0.031, 0.105)], "twist": 0.0, "tilt": 0.0, "drive": 0.0,
			"balance": 0.0, "off_hand": guard.hand, "kneeup": 0.0, "toe": 0.0,
			"sway": 0.0, "pivot": 0.0, "turn1": 0.0, "recline": 0.0, "look": 1.0})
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
		["mid", _]:
			return _push_kick(ready)
	return _slide(ready)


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
	var wound: Dictionary = _make(ready, {"hip": 0.8, "lean": 0.08, "twist": -0.2,
			"feet": [Vector3(-0.02, 0.031, -0.1), Vector3(0.18, 0.72, 0.1)], "hand": Vector3(0.12, 1.05, -0.28),
			"blade": Vector3(0.3, 0.95, -0.1)})
	# The hips follow the knee through and the sword arm pulls back against it.
	var struck: Dictionary = _make(wound, {"hip": 0.82, "lean": 0.12, "drive": 0.16, "twist": 0.3,
			"yaw": -0.1, "hand": Vector3(-0.12, 0.98, -0.34), "blade": Vector3(-0.2, 0.95, -0.2),
			"feet": [Vector3(0.02, 0.031, -0.1), Vector3(0.95, 1.0, 0.1)]})
	return [wound, struck, struck]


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


static func _mix(from: Dictionary, to: Dictionary, part: float) -> Dictionary:
	var pose: Dictionary = from.duplicate()
	for key: String in ["hand", "off_hand"]:
		pose[key] = (from[key] as Vector3).lerp(to[key], part)
	for key: String in ["length", "hip", "lean", "yaw", "twist", "tilt", "drive", "balance", "kneeup", "toe",
			"sway", "pivot", "turn1", "recline", "look"]:
		pose[key] = lerpf(from[key], to[key], part)
	pose.feet = [(from.feet[0] as Vector3).lerp(to.feet[0], part),
			_swung(from, to, pose, part)]
	# A sweep goes round its arc, not straight across it, and turns on the ball
	# of its standing foot.
	if from.has("sweep") and to.has("sweep"):
		pose.sweep = lerpf(from.sweep, to.sweep, part)
		pose.feet = [KickSweep.standing(pose.pivot), KickSweep.on_arc(pose)]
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
	sized.sway = float(pose.sway) * scale
	sized.feet = [(pose.feet[0] as Vector3) * scale, (pose.feet[1] as Vector3) * scale]
	return sized
