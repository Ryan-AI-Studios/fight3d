# The poses of a crumple, by ticks since the blow. Places are x forward, y up and
# z to his right, in shares of the hips' standing height; angles in degrees.
# pitch bends him forward, roll tips him to his right, yaw turns him, neck is the
# head's own bend. staff is the way the weapon points from the right hand.
extends RefCounted

## The fall's ticks in the rules, after which he lies.
const FALL: int = 20
## From this tick the heap sinks into the rest on its side, to that one.
const HEAP: int = 30
const REST: int = 42

const POSES: Array[Dictionary] = [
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
	# One small bounce of hips and knees, the upper leg sliding off the lower.
	{"t": 26.0, "hips": Vector3(-0.3, 0.29, 0.14), "pitch": 50.0, "roll": 84.0, "yaw": -43.0, "neck": 16.0,
			"toes": 15.0, "footL": Vector3(-0.02, 0.24, 0.06), "kneeL": Vector3(0.45, 0.35, 0.1),
			"footR": Vector3(-0.36, 0.09, 0.14), "kneeR": Vector3(0.3, 0.22, 0.38),
			"handL": Vector3(0.45, 0.14, 0.55), "handR": Vector3(0.55, 0.08, 0.4),
			"staff": Vector3(0.1, 0.0, 1.0)},
	{"t": 30.0, "hips": Vector3(-0.3, 0.24, 0.14), "pitch": 46.0, "roll": 86.0, "yaw": -45.0, "neck": 22.0,
			"toes": 15.0, "footL": Vector3(-0.12, 0.13, 0.14), "kneeL": Vector3(0.4, 0.18, 0.18),
			"footR": Vector3(-0.36, 0.09, 0.14), "kneeR": Vector3(0.3, 0.2, 0.38),
			"handL": Vector3(0.45, 0.09, 0.55), "handR": Vector3(0.55, 0.08, 0.4),
			"staff": Vector3(0.1, 0.0, 1.0)},
]


## The pose at a tick, each part curving through the keys and stopping at the last.
static func at(tick: float) -> Dictionary:
	var last: int = POSES.size() - 1
	var i: int = 0
	while i < last - 1 and tick >= float(POSES[i + 1].t):
		i += 1
	var from: Dictionary = POSES[i]
	var to: Dictionary = POSES[i + 1]
	var before: Dictionary = POSES[maxi(i - 1, 0)]
	var after: Dictionary = POSES[mini(i + 2, last)]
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
