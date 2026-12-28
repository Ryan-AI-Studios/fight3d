# The two throwing poses: the sword hangs low behind in the right hand while the
# open left hand gathers and throws. Loose Wind is drawn across to the right hip
# and flung out. The beam's palm sinks to the left hip in a wide, low stance and
# is thrust out along the line the rules give it. See attack_pose.gd for a pose.
extends RefCounted

const Units := preload("res://view/units.gd")

## The height a beam is drawn at, as a fraction of the fighter's.
const BEAM_HEIGHT: float = 0.62
## Meters the palm is pushed back over a beam's live ticks.
const RECOIL: float = 0.03
## Ticks a pose cut short by a blow takes to give way to the blow's own.
const SETTLE: float = 8.0
## How far the point is behind the hand along the blade, for the two-part way there.
const BACK_BLADE := Vector3(-0.72, -0.62, 0.3)
const SIDE_BLADE := Vector3(0.1, -0.4, 0.9)
const KEPT: Array[String] = ["hand", "blade", "hip", "lean", "yaw", "legs", "off_hand",
		"balance", "palm_open", "drive", "length"]


## time is the attack tick minus one, plus the fraction toward the next tick.
## guard is the ready stance.
static func at(move: Dictionary, time: float, height: float, guard: Dictionary) -> Dictionary:
	var ready: Dictionary = ready(guard)
	var start: float = float(move.start) - 1.0
	var end: float = start + float(move.live)
	var total: float = move.total
	var beam: bool = move.cast == "beam"
	var drawn: Dictionary = _beam_drawn(move, height, guard) if beam else _wind_drawn(move, height, guard)
	var thrown: Dictionary = _beam_thrown(move, height, guard) if beam else _wind_thrown(move, height, guard)
	var gathered: float = 14.0 if beam else 12.0
	var fling: float = start - (3.0 if beam else 5.0)
	if time < fling:
		return _through(ready, _aside(guard, height), drawn, time / gathered)
	if time < start:
		var part: float = (time - fling) / (start - fling)
		return blend(drawn, thrown, part * part * (3.0 - 2.0 * part)) if beam \
				else _through(drawn, _sweep(height, guard), thrown, part)
	# The arm stays out while the beam lives and lowers only as it thins.
	var held: float = end + (8.0 if beam else 5.0)
	var out: Dictionary = thrown.duplicate()
	if beam:
		var back: float = smoothstep(start, end, time)
		out.off_hand = (out.off_hand as Vector3) + Vector3.LEFT * RECOIL * back
		out.lean = float(out.lean) - 0.06 * back
	if time < held:
		return out
	var rested: float = total - 5.0
	return _through(out, _aside(guard, height), ready, (time - held) / maxf(rested - held, 1.0))


## Keeps what was last drawn of a throw, and when a blow cuts it short, eases from
## there into the blow's pose, so that nothing jumps.
static func settle(shape: Dictionary, last: Dictionary, move: Dictionary, action: String,
		action_time: float) -> void:
	if move.has("cast"):
		last.clear()
		for key: String in KEPT:
			if shape.has(key):
				last[key] = shape[key]
		return
	if last.is_empty():
		return
	if not action in ["stagger", "launched", "fall"] or action_time >= SETTLE:
		last.clear()
		return
	var part: float = smoothstep(0.0, SETTLE, action_time)
	var hand: Vector3 = shape.hand
	var blade: Vector3 = (shape.blade as Vector3).normalized()
	var goal: Dictionary = shape.duplicate()
	goal.merge({"off_hand": hand - blade * 0.09, "balance": 1.0, "palm_open": 0.0, "drive": 0.0}, true)
	shape.merge(blend(whole(last), goal, part), true)


## A pose with every part a blend needs, the left hand on the hilt where the
## pose says nothing of it.
static func whole(pose: Dictionary) -> Dictionary:
	var found: Dictionary = ready(pose)
	found.merge(pose, true)
	return found


## The guard with the left hand named where it holds the hilt.
static func ready(guard: Dictionary) -> Dictionary:
	var pose: Dictionary = guard.duplicate()
	var blade: Vector3 = (pose.blade as Vector3).normalized()
	pose.merge({"off_hand": (pose.hand as Vector3) - blade * 0.09, "balance": 1.0, "palm_open": 0.0,
			"drive": 0.0}, true)
	return pose


# Half way between the guard and the low carry, so that the point swings down
# outside the body and never through it.
static func _aside(guard: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = ready(guard)
	pose.merge({"hand": Vector3(0.16, height * 0.53, 0.34), "blade": SIDE_BLADE,
			"off_hand": Vector3(0.22, height * 0.57, -0.14), "palm_open": 0.5, "hip": height * 0.42}, true)
	return pose


static func _carried(guard: Dictionary, height: float, hip: float) -> Dictionary:
	var pose: Dictionary = ready(guard)
	pose.merge({"hand": Vector3(-0.16, hip + 0.12, 0.36), "blade": BACK_BLADE, "hip": hip,
			"palm_open": 1.0}, true)
	return pose


static func _beam_drawn(move: Dictionary, height: float, guard: Dictionary) -> Dictionary:
	var pose: Dictionary = _carried(guard, height, height * 0.36)
	pose.merge({"off_hand": Vector3(0.34, height * 0.47, -0.2), "lean": 0.3, "yaw": 0.55,
			"legs": [Vector2(0.95, -1.15), Vector2(-0.6, -0.55)]}, true)
	return pose


static func _beam_thrown(move: Dictionary, height: float, guard: Dictionary) -> Dictionary:
	var pose: Dictionary = _carried(guard, height, height * 0.37)
	pose.merge({"off_hand": Vector3(float(move.from) / Units.METER, height * BEAM_HEIGHT, 0.0),
			"lean": 0.10, "yaw": 0.05, "drive": -0.09,
			"legs": [Vector2(0.95, -1.05), Vector2(-0.65, -0.35)]}, true)
	return pose


static func _wind_drawn(move: Dictionary, height: float, guard: Dictionary) -> Dictionary:
	var pose: Dictionary = _carried(guard, height, height * 0.42)
	pose.merge({"off_hand": Vector3(0.04, height * 0.51, 0.2), "lean": 0.16, "yaw": -0.6,
			"legs": [Vector2(0.45, -0.55), Vector2(-0.3, -0.4)]}, true)
	return pose


# The hand's way out: forward and past the middle.
static func _sweep(height: float, guard: Dictionary) -> Dictionary:
	var pose: Dictionary = _carried(guard, height, height * 0.42)
	pose.merge({"off_hand": Vector3(0.42, height * 0.58, -0.04), "lean": 0.22, "yaw": -0.3,
			"legs": [Vector2(0.55, -0.65), Vector2(-0.35, -0.4)]}, true)
	return pose


# At release the palm is where the rules make the shot, half the fighter up.
static func _wind_thrown(move: Dictionary, height: float, guard: Dictionary) -> Dictionary:
	var pose: Dictionary = _carried(guard, height, height * 0.42)
	pose.merge({"off_hand": Vector3(float(move.throws) / Units.METER, height * 0.52, -0.06),
			"lean": 0.26, "yaw": 0.1, "legs": [Vector2(0.65, -0.75), Vector2(-0.4, -0.4)]}, true)
	return pose


static func _through(from: Dictionary, by: Dictionary, to: Dictionary, part: float) -> Dictionary:
	var p: float = clampf(part, 0.0, 1.0)
	p = p * p * (3.0 - 2.0 * p)
	return blend(blend(from, by, p), blend(by, to, p), p)


static func blend(from: Dictionary, to: Dictionary, part: float) -> Dictionary:
	var result: Dictionary = to.duplicate()
	for key: String in ["hand", "off_hand"]:
		result[key] = (from[key] as Vector3).lerp(to[key], part)
	var first: Vector3 = (from.blade as Vector3).normalized()
	var second: Vector3 = (to.blade as Vector3).normalized()
	var axis: Vector3 = first.cross(second)
	result.blade = first.rotated(axis.normalized(), first.angle_to(second) * part) \
			if axis.length() > 0.001 else second
	for key: String in ["length", "hip", "lean", "yaw", "balance", "palm_open", "drive"]:
		result[key] = lerpf(from.get(key, 0.0), to.get(key, 0.0), part)
	result.legs = [(from.legs[0] as Vector2).lerp(to.legs[0], part),
			(from.legs[1] as Vector2).lerp(to.legs[1], part)]
	return result
