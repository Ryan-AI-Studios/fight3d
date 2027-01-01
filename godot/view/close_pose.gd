# The close strikes of the sword fighter: an elbow with the free arm, the pommel
# and a knee. Short: nothing is drawn back past his own shoulder, and the blade
# stays by him. Where the other stands nearer or farther, the hips and the front
# foot go that much less or more.
extends RefCounted

const AttackPose := preload("res://view/attack_pose.gd")

## The ticks before the hit that the strike itself takes.
const SNAP: float = 5.0
## The most the hips go forward to reach, in meters.
const MOST: float = 0.65
## The lowest a jaw is taken to be under the usual, in meters: a shorter one's,
## standing. One who ducks is no lower to this, or he would be sat down to.
const LOWEST: float = -0.15
## How far ahead of him each strikes with his hips at home, in meters.
const REACHED: Dictionary = {"elbow": 0.29, "pommel": 0.48, "knee": 0.445}


## time is the attack tick minus one, plus the fraction toward the next tick.
## guard is the stance it leaves from and returns to, and land is where the blow
## is to land, as attack_pose.gd's contact() has it.
static func at(move: Dictionary, time: float, height: float, guard: Dictionary,
		land: Vector3) -> Dictionary:
	var scale: float = height / 1.75
	var ready: Dictionary = guard.duplicate()
	ready.merge({"feet": [Vector3(0.14, 0.031, -0.12), Vector3(-0.22, 0.031, 0.14)], "drive": 0.0,
			"balance": 0.0, "off_hand": guard.hand, "kneeup": 0.0, "toe": 0.0}, true)
	var step: float = clampf(land.x - float(REACHED[move.close]) * scale, -0.12, MOST)
	# A shorter or taller one's jaw is lower or higher.
	var over: float = maxf(land.y - height * float(AttackPose.AIM[move.height]), LOWEST)
	var keys: Array = _keys(String(move.close), ready, height, step, over)
	var hit: float = float(move.start) - 1.0
	var last: float = hit + float(move.live) - 1.0
	var total: float = float(move.total)
	var track: Array = [[0.0, ready], [maxf(hit - SNAP, 1.0), keys[0]], [hit, keys[1]], [last, keys[2]]]
	if move.close == "knee":
		# Down again at once: the leg is on the floor long before he is free.
		var down: float = maxf(hit + 4.0, last)
		track.append_array([[down, keys[2]], [down + 4.0, keys[3]]])
	else:
		track.append([last + (total - last) * 0.15, keys[2]])
	track.append([total - 1.0, ready])
	return _along(track, time)


## Where the other's chest was as the blow reached him. The blow pushes him off,
## and a body still aiming at him would slide after him.
static func kept(memory: Dictionary, move: Dictionary, time: float, chest: Vector3) -> Vector3:
	if time <= float(move.start) - 1.0 or not memory.has("close_chest"):
		memory.close_chest = chest
	return memory.close_chest


static func _keys(kind: String, ready: Dictionary, height: float, step: float,
		over: float) -> Array:
	var h: float = height
	var stepped: Array = [Vector3(0.14 + maxf(step, 0.0), 0.031, -0.12),
			Vector3(-0.22 + maxf(step, 0.0) * 0.6, 0.031, 0.14)]
	var wound: Dictionary
	var struck: Dictionary
	match kind:
		"elbow":
			wound = _made(ready, {"hand": Vector3(0.14, h * 0.55, 0.24), "blade": Vector3(0.1, -0.8, 0.55),
					"off_hand": Vector3(0.14, h * 0.7, -0.2), "balance": 1.0, "hip": h * 0.45,
					"lean": 0.08})
			struck = _made(wound, {"hand": Vector3(-0.02 + step, h * 0.55, 0.3),
					"blade": Vector3(-0.78, -0.5, 0.36), "off_hand": Vector3(0.08 + step, h * 0.75 + over * 2.0, 0.04),
					"drive": step + 0.03, "lean": 0.2, "yaw": -0.34, "hip": h * 0.425, "feet": stepped})
		"pommel":
			wound = _made(ready, {"hand": Vector3(0.2, h * 0.6, 0.16), "blade": Vector3(0.2, -0.8, 0.55),
					"hip": h * 0.44, "lean": 0.08})
			struck = _made(wound, {"hand": Vector3(0.3 + step, h * 0.67 + over * 2.2, 0.05),
					"blade": Vector3(-0.9, -0.3 + over, 0.7), "drive": step, "lean": 0.22, "hip": h * 0.43 + minf(over, 0.0) * 0.8,
					"feet": stepped})
		_:
			wound = _made(ready, {"hand": Vector3(0.1, h * 0.56, 0.24), "blade": Vector3(0.1, -0.7, 0.7),
					"off_hand": Vector3(0.42, h * 0.72, -0.14), "balance": 1.0, "hip": h * 0.47,
					"lean": 0.05, "feet": [stepped[0] * Vector3(0.6, 1.0, 1.0),
					Vector3(-0.15, 0.14, 0.14)], "drive": step * 0.5, "kneeup": 0.5})
			struck = _made(wound, {"hand": Vector3(-0.12 + step, h * 0.52, 0.3),
					"blade": Vector3(-0.7, -0.5, 0.5), "off_hand": Vector3(0.36 + step, h * 0.7, -0.08),
					"drive": step + 0.06, "lean": -0.3, "hip": h * 0.515, "kneeup": 1.0,
					"feet": [stepped[0], Vector3(step + 0.28, h * 0.4, 0.1)], "toe": 1.0})
	var through: Dictionary = struck
	if kind == "elbow":
		through = _made(struck, {"drive": step + 0.12, "yaw": -0.45,
				"off_hand": Vector3(0.16 + step, h * 0.74 + over * 2.0, 0.14)})
	# A knee has its foot back on the floor.
	var landed: Dictionary = _made(struck, {"feet": stepped, "kneeup": 0.0, "toe": 0.0, "lean": 0.0,
			"drive": maxf(step, 0.0) * 0.6, "hip": h * 0.46})
	return [wound, struck, through, landed]


static func _made(from: Dictionary, changes: Dictionary) -> Dictionary:
	var pose: Dictionary = from.duplicate()
	pose.merge(changes, true)
	return pose


# Eased from each [tick, pose] to the next: the last way in fastest.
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
		if key == "blade":
			out[key] = (a[key] as Vector3).normalized().slerp((b[key] as Vector3).normalized(), part)
		elif b[key] is float:
			out[key] = lerpf(a.get(key, b[key]), b[key], part)
		elif b[key] is Vector3:
			out[key] = (a.get(key, b[key]) as Vector3).lerp(b[key], part)
		elif b[key] is Array:
			var pair: Array = []
			for k: int in 2:
				pair.append(a.get(key, b[key])[k].lerp(b[key][k], part))
			out[key] = pair
	return out
