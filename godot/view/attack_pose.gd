# Where the hands, blade and legs are during a move, worked out from the move's
# data so that no hand-made clips are needed. Body space: feet at the origin,
# front +x, the fighter's right +z. A pose is a Dictionary of:
# hand, blade (direction), length, hip, lean, legs (hip and knee bend each),
# yaw (turn of the trunk).
extends RefCounted

const Units := preload("res://view/units.gd")

## How high each attack height is aimed, as a fraction of standing height.
const AIM: Dictionary = {"high": 0.84, "mid": 0.58, "low": 0.2}
## The blade at rest, in meters.
const BLADE: float = 1.0
## How far in front of the body the hands are when a cut lands.
const HANDS_OUT: float = 0.45
## Where a horizontal is drawn back to, level, turned from the front to the right.
const DRAWN: Vector3 = Vector3(-0.9, 0.0, 0.44)


## The ready stance.
static func guard(height: float) -> Dictionary:
	return {"hand": Vector3(0.38, height * 0.58, 0.04), "blade": Vector3(0.8, 0.6, 0.0),
			"length": BLADE, "hip": height * 0.45, "lean": 0.08, "yaw": 0.0,
			"legs": [Vector2(0.25, -0.35), Vector2(-0.1, -0.25)]}


## time is the attack tick minus one, plus the fraction toward the next tick.
static func at(move: Dictionary, time: float, height: float) -> Dictionary:
	var start: float = float(move.start) - 1.0
	var end: float = start + float(move.live)
	var rest: float = float(move.total)
	var wound: Dictionary = _wind_up(move, height)
	var done: Dictionary = _finish(move, height)
	# The swing begins just before the first live tick, so the hit is seen.
	var swing: float = maxf(start - 3.0, 0.0)
	if time < swing:
		# Get there quickly, then hold the wind-up so it can be read.
		return _blend(guard(height), wound, clampf(time / maxf(swing * 0.55, 1.0), 0.0, 1.0))
	if time < end:
		var part: float = clampf((time - swing) / (end - swing), 0.0, 1.0)
		# 1 as the swing leaves the wind-up, 0 from the first live tick on.
		var lead: float = clampf((start - time) / maxf(start - swing, 1.0), 0.0, 1.0)
		var pose: Dictionary = _swing(move, height, part, lead)
		# A kick reaches with the leg, so the sword stays its own length.
		if move.kind != "kick":
			pose.length = maxf(float(move.reach) / Units.METER - HANDS_OUT, BLADE)
		return pose
	var back: float = clampf((time - end) / maxf(rest - end, 1.0), 0.0, 1.0)
	return _blend(done, guard(height), clampf((back - 0.55) / 0.45, 0.0, 1.0))


static func _blend(from: Dictionary, to: Dictionary, part: float) -> Dictionary:
	var result: Dictionary = {}
	result.hand = (from.hand as Vector3).lerp(to.hand, part)
	result.blade = _turn(from.blade, to.blade, part)
	for key: String in ["length", "hip", "lean", "yaw"]:
		result[key] = lerpf(from[key], to[key], part)
	result.legs = [(from.legs[0] as Vector2).lerp(to.legs[0], part),
			(from.legs[1] as Vector2).lerp(to.legs[1], part)]
	return result


# Turns one direction into another at full length. Exactly opposite ones have no
# single arc between them, so any side will do.
static func _turn(from: Vector3, to: Vector3, part: float) -> Vector3:
	var start: Vector3 = from.normalized()
	var end: Vector3 = to.normalized()
	var axis: Vector3 = start.cross(end)
	if axis.length() < 0.001:
		axis = start.cross(Vector3.UP if absf(start.y) < 0.9 else Vector3.RIGHT)
	return start.rotated(axis.normalized(), start.angle_to(end) * part)


static func _wind_up(move: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = _stance(move, height)
	var aim: float = height * float(AIM[move.height])
	match String(move.kind):
		"horizontal":
			# Level at the height it will strike, drawn back to the right.
			pose.hand = Vector3(-0.12, aim, 0.36)
			pose.blade = DRAWN
			pose.yaw = -0.7
		"vertical":
			if move.on_hit == "launch":
				# A rising cut starts low behind. Leaning out to the side, it is
				# drawn back past the body and not down through the floor.
				pose.hand = Vector3(-0.1, height * 0.4, 0.2)
				pose.blade = Vector3(-0.72, -0.62, 0.3)
			else:
				# Raised high over the head.
				pose.hand = Vector3(-0.05, float(pose.hip) + height * 0.62, 0.05)
				pose.blade = Vector3(-0.5, 0.87, 0.0)
		"kick":
			pose.hand = Vector3(0.0, height * 0.6, 0.3)
			pose.blade = Vector3(-0.7, -0.4, 0.55)
			pose.legs[0] = Vector2(_kick_angle(move), -1.9)
	return pose


static func _swing(move: Dictionary, height: float, part: float, lead: float = 0.0) -> Dictionary:
	var pose: Dictionary = _stance(move, height)
	var aim: float = height * float(AIM[move.height])
	match String(move.kind):
		"horizontal":
			var cover: float = Units.radians(float(move.cover))
			var angle: float = lerpf(cover + 0.3, -cover, part)
			# Catches up with the arc from where the wind-up left the blade.
			angle += (atan2(DRAWN.z, DRAWN.x) - cover - 0.3) * lead
			pose.blade = Vector3(cos(angle), 0.0, sin(angle))
			pose.hand = Vector3(cos(angle) * HANDS_OUT, aim, sin(angle) * HANDS_OUT)
			pose.yaw = lerpf(-0.7, 0.6, part)
		"vertical":
			var low: float = -0.45 if move.height == "low" else -0.08
			var from: float = -2.3 if move.on_hit == "launch" else 2.1
			var to: float = 1.2 if move.on_hit == "launch" else low
			var angle: float = lerpf(from, to, part)
			pose.blade = Vector3(cos(angle), sin(angle), 0.0)
			pose.hand = Vector3(HANDS_OUT, aim + sin(angle) * 0.25, 0.04)
			pose.lean = float(pose.lean) + 0.2 * part
		"kick":
			pose.hand = Vector3(-0.05, height * 0.6, 0.35)
			pose.blade = Vector3(-0.75, -0.3, 0.6)
			pose.lean = -0.25 if move.height == "high" else float(pose.lean)
			var out: float = clampf(part * 2.0, 0.0, 1.0)
			pose.legs[0] = Vector2(_kick_angle(move), lerpf(-1.9, -0.05, out))
	return pose


static func _finish(move: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = _swing(move, height, 1.0)
	pose.length = BLADE
	return pose


static func _kick_angle(move: Dictionary) -> float:
	return {"high": 1.9, "mid": 1.45, "low": 0.75}[move.height]


# Low attacks crouch from the first tick, so the height shows in the wind-up.
static func _stance(move: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = guard(height)
	if move.height == "low":
		pose.hip = height * 0.24
		pose.lean = 0.55
		pose.legs = [Vector2(1.2, -2.1), Vector2(0.55, -1.7)]
	elif move.height == "high":
		pose.hip = height * 0.47
		pose.lean = -0.05
		pose.legs = [Vector2(0.2, -0.2), Vector2(-0.2, -0.15)]
	else:
		pose.hip = height * 0.4
		pose.lean = 0.2
		pose.legs = [Vector2(0.55, -0.7), Vector2(-0.3, -0.45)]
	if move.direction == "up":
		pose.legs = [Vector2(1.0, -1.7), Vector2(0.4, -1.5)]
	return pose
