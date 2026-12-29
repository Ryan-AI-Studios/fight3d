# The poses of a crumple. Places are x forward, y up and z to his right, in
# shares of the hips' standing height; angles in degrees. pitch bends him
# forward, roll tips him to his right, yaw turns him, neck and tilt are the
# head's own bend forward and to the right. staff is the way the weapon points
# from the right hand. They are written for one who tips over his right hip;
# at() and up() give the mirror of them for the left.
extends RefCounted

## The fall's ticks in the rules, after which he lies, and those of getting up.
const FALL: int = 20
const RISE: int = 14
## The fall's ticks up to here are FALLING, and from here on LYING.
const TURN: float = 18.0
## The last key: from here he is at rest.
const REST: float = 42.0
## Where the dropped staff lies, its middle and the way it runs.
const ROD_AT: Vector3 = Vector3(0.3, 0.0, -0.72)
const ROD_ALONG: Vector3 = Vector3(1.0, 0.0, 0.1)

# Down to the hip, then caving in. The keys past 16 only shape the curve to 18.
const FALLING: Array[Dictionary] = [
	# Folding round the blow: belly in, shoulders forward, the head late.
	{"t": 0.0, "hips": Vector3(-0.03, 0.92, 0.0), "pitch": 15.0, "roll": 0.0, "yaw": 0.0, "neck": -10.0,
			"toes": 15.0, "footL": Vector3(0.28, 0.09, -0.24), "kneeL": Vector3(0.45, 0.5, -0.32),
			"footR": Vector3(-0.26, 0.09, 0.24), "kneeR": Vector3(0.05, 0.5, 0.36),
			"handL": Vector3(0.3, 0.9, -0.3), "handR": Vector3(0.3, 0.9, 0.3),
			"staff": Vector3(0.7, 0.2, -0.7)},
	{"t": 3.0, "hips": Vector3(-0.08, 0.84, 0.0), "pitch": 38.0, "roll": 2.0, "yaw": 0.0, "neck": -14.0,
			"toes": 25.0, "footL": Vector3(0.28, 0.09, -0.24), "kneeL": Vector3(0.45, 0.45, -0.42),
			"footR": Vector3(-0.26, 0.09, 0.24), "kneeR": Vector3(0.1, 0.42, 0.45),
			"handL": Vector3(0.42, 0.75, -0.22), "handR": Vector3(0.38, 0.7, 0.3),
			"staff": Vector3(0.7, -0.25, -0.67)},
	# The knees give, the right a little first, pointing apart.
	{"t": 9.0, "hips": Vector3(-0.2, 0.42, 0.06), "pitch": 30.0, "roll": 8.0, "yaw": -8.0, "neck": 5.0,
			"toes": 35.0, "footL": Vector3(0.22, 0.09, -0.3), "kneeL": Vector3(0.4, 0.32, -0.55),
			"footR": Vector3(-0.42, 0.1, 0.3), "kneeR": Vector3(0.25, 0.2, 0.42),
			"handL": Vector3(0.25, 0.55, -0.35), "handR": Vector3(0.35, 0.3, 0.42),
			"staff": Vector3(0.75, -0.45, -0.5)},
	# The right knee and shin are down, then the hip on that side.
	{"t": 12.0, "hips": Vector3(-0.26, 0.27, 0.12), "pitch": 40.0, "roll": 18.0, "yaw": -15.0, "neck": 14.0,
			"toes": 35.0, "footL": Vector3(0.2, 0.09, -0.3), "kneeL": Vector3(0.3, 0.45, -0.45),
			"footR": Vector3(-0.5, 0.08, 0.25), "kneeR": Vector3(0.25, 0.2, 0.42),
			"handL": Vector3(0.25, 0.4, 0.05), "handR": Vector3(0.3, 0.18, 0.55),
			"staff": Vector3(0.8, -0.1, -0.6)},
	# The trunk caves in over the hips; he tips, the free hand reaching out.
	{"t": 16.0, "hips": Vector3(-0.3, 0.24, 0.14), "pitch": 62.0, "roll": 42.0, "yaw": -26.0, "neck": 26.0,
			"toes": 30.0, "footL": Vector3(0.18, 0.1, -0.25), "kneeL": Vector3(0.35, 0.45, -0.3),
			"footR": Vector3(-0.46, 0.08, 0.2), "kneeR": Vector3(0.27, 0.2, 0.38),
			"handL": Vector3(0.3, 0.12, 0.55), "handR": Vector3(0.45, 0.1, 0.55),
			"staff": Vector3(0.75, 0.0, 0.66)},
	# The elbow gives; shoulder, then the side of the head, softly.
	{"t": 22.0, "hips": Vector3(-0.3, 0.24, 0.14), "pitch": 48.0, "roll": 80.0, "yaw": -40.0, "neck": 20.0,
			"toes": 20.0, "footL": Vector3(0.1, 0.22, -0.02), "kneeL": Vector3(0.45, 0.35, 0.0),
			"footR": Vector3(-0.38, 0.09, 0.16), "kneeR": Vector3(0.3, 0.2, 0.4),
			"handL": Vector3(0.4, 0.09, 0.6), "handR": Vector3(0.55, 0.08, 0.4),
			"staff": Vector3(0.1, 0.0, 1.0)},
	{"t": 26.0, "hips": Vector3(-0.3, 0.29, 0.14), "pitch": 50.0, "roll": 84.0, "yaw": -43.0, "neck": 16.0,
			"toes": 15.0, "footL": Vector3(-0.02, 0.24, 0.06), "kneeL": Vector3(0.45, 0.35, 0.1),
			"footR": Vector3(-0.36, 0.09, 0.14), "kneeR": Vector3(0.3, 0.22, 0.38),
			"handL": Vector3(0.45, 0.14, 0.55), "handR": Vector3(0.55, 0.08, 0.4),
			"staff": Vector3(0.1, 0.0, 1.0)},
]

# The trunk goes down past the knees: shoulder, then the side of the head. He
# rests in a loose curl on his side, the upper knee forward on the floor.
const LYING: Array[Dictionary] = [
	{"t": 22.0, "hips": Vector3(-0.3, 0.27, 0.14), "pitch": 48.0, "roll": 72.0, "yaw": 0.0, "neck": 15.0,
			"tilt": 2.0, "toes": 20.0, "footL": Vector3(-0.2, 0.2, -0.3), "kneeL": Vector3(0.25, 0.4, -0.45),
			"footR": Vector3(-0.45, 0.1, -0.05), "kneeR": Vector3(0.6, 0.15, -0.05),
			"handL": Vector3(0.2, 0.35, -0.15), "handR": Vector3(0.55, 0.1, -0.2),
			"staff": Vector3(1.0, 0.0, 0.1)},
	# The head is down; one small bounce of the hips.
	{"t": 26.0, "hips": Vector3(-0.3, 0.31, 0.14), "pitch": 42.0, "roll": 82.0, "yaw": 20.0, "neck": 18.0,
			"tilt": 12.0, "toes": 18.0, "footL": Vector3(-0.35, 0.16, -0.45), "kneeL": Vector3(0.25, 0.22, -0.5),
			"footR": Vector3(-0.62, 0.1, -0.35), "kneeR": Vector3(0.25, 0.15, -0.45),
			"handL": Vector3(0.1, 0.22, -0.1), "handR": Vector3(0.55, 0.07, -0.3),
			"staff": Vector3(1.0, 0.0, 0.1)},
	{"t": 32.0, "hips": Vector3(-0.3, 0.27, 0.14), "pitch": 40.0, "roll": 80.0, "yaw": 24.0, "neck": 22.0,
			"tilt": 14.0, "toes": 15.0, "footL": Vector3(-0.42, 0.12, -0.56), "kneeL": Vector3(0.2, 0.15, -0.5),
			"footR": Vector3(-0.65, 0.1, -0.42), "kneeR": Vector3(-0.1, 0.15, -0.5),
			"handL": Vector3(0.05, 0.14, -0.1), "handR": Vector3(0.55, 0.06, -0.3),
			"staff": Vector3(1.0, 0.0, 0.1)},
	{"t": 42.0, "hips": Vector3(-0.3, 0.26, 0.14), "pitch": 38.0, "roll": 80.0, "yaw": 26.0, "neck": 24.0,
			"tilt": 15.0, "toes": 15.0, "footL": Vector3(-0.43, 0.12, -0.57), "kneeL": Vector3(0.2, 0.15, -0.5),
			"footR": Vector3(-0.66, 0.1, -0.43), "kneeR": Vector3(-0.1, 0.15, -0.5),
			"handL": Vector3(0.05, 0.12, -0.1), "handR": Vector3(0.55, 0.05, -0.31),
			"staff": Vector3(1.0, 0.0, 0.1)},
]

# Getting up, by the part of it done: a hand to the floor, hands and knees, one
# foot forward. From there the game's own stance takes over. The first key is
# the rest.
const RISING: Array[Dictionary] = [
	{"t": 0.35, "hips": Vector3(-0.28, 0.38, 0.1), "pitch": 60.0, "roll": 45.0, "yaw": 10.0, "neck": -5.0,
			"tilt": 0.0, "toes": 15.0, "footL": Vector3(-0.6, 0.09, -0.32), "kneeL": Vector3(0.05, 0.1, -0.45),
			"footR": Vector3(-0.68, 0.08, 0.05), "kneeR": Vector3(-0.1, 0.1, 0.05),
			"handL": Vector3(0.35, 0.08, -0.35), "handR": Vector3(0.45, 0.07, 0.1),
			"staff": Vector3(1.0, 0.0, 0.1)},
	{"t": 0.6, "hips": Vector3(-0.22, 0.52, 0.02), "pitch": 72.0, "roll": 0.0, "yaw": 0.0, "neck": -30.0,
			"tilt": 0.0, "toes": 15.0, "footL": Vector3(-0.68, 0.09, -0.25), "kneeL": Vector3(-0.1, 0.1, -0.3),
			"footR": Vector3(-0.68, 0.08, 0.25), "kneeR": Vector3(-0.1, 0.1, 0.3),
			"handL": Vector3(0.38, 0.08, -0.28), "handR": Vector3(0.38, 0.12, 0.28),
			"staff": Vector3(1.0, 0.0, 0.1)},
	{"t": 0.82, "hips": Vector3(-0.1, 0.6, 0.0), "pitch": 35.0, "roll": 0.0, "yaw": 0.0, "neck": -18.0,
			"tilt": 0.0, "toes": 15.0, "footL": Vector3(0.3, 0.09, -0.25), "kneeL": Vector3(0.45, 0.6, -0.3),
			"footR": Vector3(-0.55, 0.09, 0.25), "kneeR": Vector3(-0.05, 0.1, 0.3),
			"handL": Vector3(0.35, 0.55, -0.3), "handR": Vector3(0.3, 0.45, 0.3),
			"staff": Vector3(1.0, -0.1, 0.0)},
]


## The fall's pose so many ticks after the blow.
static func at(tick: float, left: bool) -> Dictionary:
	var pose: Dictionary
	if tick <= TURN:
		pose = _curve(FALLING, tick)
	else:
		var joined: Dictionary = _curve(FALLING, TURN).duplicate()
		joined.t = TURN
		joined.tilt = 0.0
		var keys: Array[Dictionary] = [joined]
		keys.append_array(LYING)
		pose = _curve(keys, tick)
	return _mirrored(pose) if left else pose


## The pose of getting up with this part of it done, from 0 to RISING's last.
static func up(part: float, left: bool) -> Dictionary:
	var rest: Dictionary = (LYING[LYING.size() - 1] as Dictionary).duplicate()
	rest.t = 0.0
	var keys: Array[Dictionary] = [rest]
	keys.append_array(RISING)
	var pose: Dictionary = _curve(keys, part)
	return _mirrored(pose) if left else pose


# The same pose for the other hip: left and right change places.
static func _mirrored(pose: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: String in pose:
		var other: String = key
		if key.ends_with("L"):
			other = key.left(-1) + "R"
		elif key.ends_with("R"):
			other = key.left(-1) + "L"
		var value: Variant = pose[key]
		if value is Vector3:
			out[other] = (value as Vector3) * Vector3(1.0, 1.0, -1.0)
		else:
			out[other] = -float(value) if key in ["roll", "yaw", "tilt"] else float(value)
	return out


# Each part curves through the keys and stops at the last.
static func _curve(keys: Array[Dictionary], tick: float) -> Dictionary:
	var last: int = keys.size() - 1
	var i: int = 0
	while i < last - 1 and tick >= float(keys[i + 1].t):
		i += 1
	var from: Dictionary = keys[i]
	var to: Dictionary = keys[i + 1]
	var before: Dictionary = keys[maxi(i - 1, 0)]
	var after: Dictionary = keys[mini(i + 2, last)]
	var span: float = float(to.t) - float(from.t)
	var part: float = clampf((tick - float(from.t)) / span, 0.0, 1.0)
	var out: Dictionary = {}
	for key: String in from:
		if from[key] is Vector3:
			out[key] = (from[key] as Vector3).cubic_interpolate_in_time(to[key], before[key], after[key],
					part, span, float(before.t) - float(from.t), float(after.t) - float(from.t))
		else:
			out[key] = cubic_interpolate_in_time(from[key], to[key], before[key], after[key], part, span,
					float(before.t) - float(from.t), float(after.t) - float(from.t))
	return out
