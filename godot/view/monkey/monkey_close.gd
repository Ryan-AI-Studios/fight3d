# The close strikes of the staff fighter: an elbow with the free arm, the near
# end of the staff up under the chin and a knee. The staff stays along his body
# with the hands far apart. Poses as monkey_strike.gd has them, the right palm
# as hand.
extends RefCounted

const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")

const SNAP: float = 5.0
const MOST: float = 0.5
const KNEE_MOST: float = 0.68
const REACHED: Dictionary = {"elbow": 0.48, "butt": 0.62, "knee": 0.28}


## target is where the blow is to land, in the figures' own meters, and ready the
## guard with the hand on the staff.
static func at(move: Dictionary, time: float, ready: Dictionary, target: Vector3) -> Dictionary:
	# A knee has no longer leg to give: its hips go farther.
	var step: float = clampf(target.x - float(REACHED[move.close]), -0.05,
			KNEE_MOST if move.close == "knee" else MOST)
	# What a later pose turns must be here too, or it would snap back.
	ready = ready.merged({"kneeup": 0.0, "elbow_low": 0.0})
	# A low head leans in: the knee stops short of it.
	# One lower than any who stands is ducking, his face out in front: no stopping
	# short of that.
	if move.close == "knee" and target.y > MonkeyPose.TALL * 0.56:
		step -= maxf(MonkeyPose.TALL * 0.67 - target.y, 0.0) * 0.6
	# A tall one's shoulder is higher and further: up and in to it, past the hands.
	var tall: float = maxf(target.y - MonkeyPose.TALL * 0.84, 0.0) if move.close == "elbow" else 0.0
	step += tall * 1.6
	var keys: Array = _keys(String(move.close), ready, step, target)
	var hit: float = float(move.start) - 1.0
	var last: float = hit + float(move.live) - 1.0
	var total: float = float(move.total)
	var track: Array = [[0.0, ready], [maxf(hit - SNAP, 1.0), keys[0]], [hit, keys[1]], [last, keys[2]]]
	if move.close == "knee":
		# Down again at once: the leg is on the floor long before he is free.
		var down: float = maxf(hit + 4.0, last)
		track.append_array([[down, keys[2]], [down + 5.0, keys[3]]])
	else:
		track.append([last + (total - last) * 0.15, keys[2]])
	track.append([total - 1.0, ready])
	return _along(track, time)


static func _keys(kind: String, ready: Dictionary, step: float, target: Vector3) -> Array:
	var on: float = maxf(step, 0.0)
	var over: float = target.y - MonkeyPose.TALL * 0.84
	# Only so far: a jumper is high overhead, not farther off.
	var low: float = minf(target.y - MonkeyPose.TALL * 0.58, 0.35)
	var stepped: Array = [Vector3(0.3 + on, 0.031, -0.24), Vector3(-0.3 + on * 0.6, 0.031, 0.24)]
	var wound: Dictionary
	var struck: Dictionary
	match kind:
		"elbow":
			wound = _made(ready, {"hand": Vector3(0.05, 0.68, 0.3), "dir": Vector3(-0.1, 0.98, 0.1),
					"grip": -0.2, "free": 1.0, "claw": Vector3(0.14, 1.0, -0.24), "hip": 0.58, "yaw": 0.0})
			struck = _made(wound, {"hand": Vector3(-0.1 + step, 0.66, 0.32),
					"dir": Vector3(-0.4, 0.9, 0.12), "claw": Vector3(0.04 + step, 0.94 + over * 2.0 + maxf(over, 0.0) * 0.7, -0.04),
					"drive": step, "lean": -0.02 - over, "yaw": -0.35, "hip": 0.63 + over * 0.8 + maxf(over, 0.0) * 0.3, "feet": stepped})
		"butt":
			wound = _made(ready, {"hand": Vector3(0.14, 0.7, 0.26), "dir": Vector3(0.8, 0.5, -0.2),
					"grip": 0.34, "grip2": -0.26, "hip": 0.5, "lean": 0.35})
			# The end under the chin in the middle line, whichever way the staff runs.
			# A low jaw is reached down to, not stepped back from.
			var end := Vector3(target.x - 0.2 + maxf(low, 0.0) * 1.5, target.y + 0.33 + low, 0.045)
			var way := Vector3(0.46, 0.89, -0.34).normalized()
			# Into the jaw of one who ducks it comes up flatter: as steep as this
			# its other end would be under the floor, which tips the whole staff
			# and drops the near end to his hands.
			if target.y < MonkeyPose.TALL * 0.56:
				var rise: float = minf(way.y, (end.y - 0.08) / (MonkeyPose.HALF * 2.0))
				var flat: Vector2 = Vector2(way.x, way.z).normalized() * sqrt(1.0 - rise * rise)
				way = Vector3(flat.x, rise, flat.y)
				# His face is out in front of him.
				end.x += 0.25
			struck = _made(wound, {"hand": end - way * (MonkeyPose.HALF - 0.42), "dir": way,
					"grip": 0.42, "grip2": -0.18, "drive": step, "elbow_low": 1.0,
					"lean": 0.2, "hip": 0.64, "feet": stepped})
		_:
			wound = _made(ready, {"hand": Vector3(0.22, 0.86, 0.3), "dir": Vector3(0.05, 0.2, -0.98),
					"grip": -0.3, "grip2": 0.3, "hip": 0.64, "lean": 0.15, "drive": step * 0.5,
					"feet": [stepped[0] * Vector3(0.6, 1.0, 1.0), Vector3(-0.2, 0.14, 0.24)]})
			struck = _made(wound, {"hand": Vector3(0.09 + step, 0.93, 0.34), "drive": step,
					"lean": -0.28, "hip": 0.8,
					"kneeup": 1.0, "feet": [stepped[0], Vector3(step + 0.0, 0.57, 0.14)]})
	var through: Dictionary = struck
	if kind == "elbow":
		through = _made(struck, {"drive": step + 0.1, "yaw": -0.55,
				"claw": Vector3(0.1 + step, 0.94 + over + maxf(over, 0.0) * 0.7, 0.12)})
	# A knee has its foot back on the floor.
	var landed: Dictionary = _made(struck, {"feet": stepped, "kneeup": 0.0, "lean": 0.05,
			"drive": on * 0.6, "hip": 0.6})
	return [wound, struck, through, landed]


static func _made(from: Dictionary, changes: Dictionary) -> Dictionary:
	var pose: Dictionary = from.duplicate()
	pose.merge(changes, true)
	return pose


static func _along(track: Array, time: float) -> Dictionary:
	var i: int = 1
	while i < track.size() - 1 and time > float(track[i][0]):
		i += 1
	var from: float = track[i - 1][0]
	var part: float = clampf((time - from) / maxf(float(track[i][0]) - from, 0.001), 0.0, 1.0)
	part = pow(part, 1.4) if i == 2 else smoothstep(0.0, 1.0, part)
	var a: Dictionary = track[i - 1][1]
	var b: Dictionary = track[i][1]
	var out: Dictionary = b.duplicate()
	for key: String in b:
		if key == "dir":
			out[key] = (a[key] as Vector3).normalized().slerp((b[key] as Vector3).normalized(), part)
		elif b[key] is float:
			out[key] = lerpf(a.get(key, 0.0), b[key], part)
		elif b[key] is Vector3:
			out[key] = (a.get(key, b[key]) as Vector3).lerp(b[key], part)
		elif b[key] is Array:
			var pair: Array = []
			for k: int in 2:
				pair.append(a.get(key, b[key])[k].lerp(b[key][k], part))
			out[key] = pair
	return out
