# What is seen of the two bodies and the camera in Five Finger Mountain's held
# scene, worked out from how far it has got and nothing else. Ticks count from
# its first.
extends RefCounted

const Scene := preload("res://view/energy/ultimate_scene.gd")
const BodyPose := preload("res://view/body_pose.gd")
const Strike := preload("res://view/monkey/monkey_strike.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")
const StandParts := preload("res://view/stand_parts.gd")
const Units := preload("res://view/units.gd")

## The staff begins to grow, the peak drops and lands, and he is seen at ease
## beside the other, where he yawns.
const GROW: int = 45
const DROP: int = 222
const LAND: int = 240
const EASED: int = 272
const YAWN: int = 292
## How far before him the staff is planted, and how far beside the other he
## ends up.
const PLANTED: float = 0.45
const BESIDE: float = 1.0


## {"from", "to", "way", "across", "plant", "rest"}: the two places, the level
## way between them, where the staff is planted and where he ends up.
static func places(state: Dictionary, rules: Dictionary, side: Vector3 = Vector3.BACK) -> Dictionary:
	var who: int = Scene.striker(state)
	var mine: Dictionary = state.fighters[who]
	var theirs: Dictionary = state.fighters[1 - who]
	var from: Vector3 = Units.point(mine.x, 0, mine.z)
	var to: Vector3 = Units.point(theirs.x, 0, theirs.z)
	var way := Vector3(to.x - from.x, 0.0, to.z - from.z)
	way = way.normalized() if way.length() > 0.001 else Vector3.RIGHT
	var across := Vector3(-way.z, 0.0, way.x)
	if across.dot(side) < 0.0:
		across = -across
	var limit: float = float(rules.arena.radius) / Units.METER - Scene.INSIDE
	# Beyond the other, where neither hides the other from the camera beside
	# them; short of the other where that is the wall.
	var rest: Vector3 = to + way * BESIDE
	if rest.length() > limit:
		rest = to - way * BESIDE
	return {"from": from, "to": to, "way": way, "across": across,
			"plant": from + way * PLANTED, "rest": rest.limit_length(limit)}


static func bodies(t: float, state: Dictionary, rules: Dictionary, heights: Array[float],
		_mouth: Vector3, _along: Vector3) -> Dictionary:
	var who: int = Scene.striker(state)
	var spots: Dictionary = places(state, rules)
	var way: Vector3 = spots.way
	var yaw: float = atan2(-way.z, way.x)
	var at: Array[Vector3] = [spots.to, spots.to]
	var turned: Array[float] = [yaw + PI, yaw + PI]
	var pose: Array[Dictionary] = [{}, {}]
	var face: Array[String] = ["pain", "pain"]
	at[who] = spots.from
	turned[who] = yaw
	if t >= float(EASED):
		at[who] = spots.rest
		# Facing where the fight was watched from, half toward the other.
		var toward: Vector3 = (spots.to as Vector3) - (spots.rest as Vector3)
		turned[who] = atan2(-toward.z, toward.x)
	pose[who] = _monkey(t, heights[who])
	face[who] = "shout" if t >= float(DROP) - 6.0 and t < float(LAND) + 8.0 else "neutral"
	pose[1 - who] = _struck(t, rules, heights[1 - who])
	return {"at": at, "yaw": turned, "pose": pose, "face": face, "sheathed": 0.0}


static func _struck(t: float, rules: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = BodyPose.of("stagger", 8.0, rules, height)
	# Looking up at it, and driven to a knee when it lands.
	var up: float = smoothstep(float(GROW) + 60.0, float(GROW) + 100.0, t)
	pose.lean = lerpf(pose.lean, -0.45, up)
	var under: float = smoothstep(float(LAND) - 3.0, float(LAND) + 2.0, t)
	pose.lean = lerpf(pose.lean, 0.9, under)
	pose.hip = lerpf(pose.hip, height * 0.3, under)
	pose.legs = [(pose.legs[0] as Vector2).lerp(Vector2(1.3, -2.0), under),
			(pose.legs[1] as Vector2).lerp(Vector2(-0.1, -1.6), under)]
	return pose


# The staff planted upright and held, pushed down on as the peak drops, then
# leant on with a yawn.
static func _monkey(t: float, height: float) -> Dictionary:
	var ready: Dictionary = Strike._ready_pose()
	var planted: Dictionary = ready.merged({"hand": Vector3(PLANTED, 0.82, 0.02), "dir": Vector3.UP,
			"grip": -0.08, "grip2": 0.3, "free": 0.0, "hip": 0.55, "lean": 0.18, "yaw": -0.2,
			"glance": 0.0, "drive": 0.0, "tail": Vector3(-0.3, 0.4, 1.8),
			"feet": [Vector3(0.24, 0.031, -0.26), Vector3(-0.26, 0.031, 0.26)]}, true)
	var called: Dictionary = planted.merged({"hand": Vector3(PLANTED, 1.05, 0.02), "grip": 0.14,
			"free": 1.0, "claw": Vector3(0.1, 1.5, -0.5), "hip": 0.66, "lean": -0.22,
			"tail": Vector3(-0.6, 0.0, 0.8)}, true)
	var slammed: Dictionary = planted.merged({"hand": Vector3(PLANTED, 0.62, 0.02), "grip": -0.28,
			"hip": 0.34, "lean": 0.6, "tail": Vector3(0.7, 0.0, 1.1)}, true)
	var leaning: Dictionary = ready.merged({"hand": Vector3(0.12, 0.95, 0.38), "dir": Vector3.UP,
			"grip": 0.05, "grip2": 0.3, "free": 1.0, "claw": Vector3(0.05, 0.55, -0.3), "hip": 0.6,
			"lean": 0.04, "yaw": 0.15, "tilt": 0.14, "glance": 0.0, "drive": 0.0,
			"tail": Vector3(-0.2, 0.7, 1.6),
			"feet": [Vector3(0.14, 0.031, -0.2), Vector3(-0.1, 0.031, 0.18)]}, true)
	var yawning: Dictionary = leaning.merged({"claw": Vector3(0.3, 1.42, -0.06), "recline": 0.3,
			"hip": 0.62, "tail": Vector3(-0.5, 0.2, 1.0)}, true)
	var pose: Dictionary
	if t >= float(EASED):
		pose = Strike._blend(leaning, yawning,
				smoothstep(float(YAWN), float(YAWN) + 14.0, t)
				- 0.6 * smoothstep(float(YAWN) + 26.0, float(YAWN) + 38.0, t), "straight")
	elif t >= float(DROP):
		pose = Strike._blend(called, slammed, smoothstep(float(LAND) - 8.0, float(LAND), t), "straight")
	elif t >= float(GROW) + 70.0:
		pose = Strike._blend(planted, called,
				smoothstep(float(GROW) + 70.0, float(GROW) + 110.0, t), "straight")
	else:
		pose = Strike._blend(ready, planted, smoothstep(0.0, 30.0, t), "straight")
	# Upright, its butt is on the floor: the hand holds it where that puts it,
	# and it stands over the same spot however tall he is.
	var scale: float = height / MonkeyPose.TALL
	var stood: float = smoothstep(0.0, 30.0, t)
	var hand: Vector3 = pose.hand
	if t < float(EASED):
		hand.x = lerpf(hand.x, PLANTED / scale, stood)
		pose.hand = hand
	pose.grip = lerpf(float(pose.grip), hand.y * scale - MonkeyPose.HALF - StandParts.CLEAR - 0.005, stood)
	var out: Dictionary = Strike._out(pose, height)
	out.merge({"monkey": true, "tip": 0.0, "spin": 0.0, "lift": 0.0}, true)
	return out


## {"from", "to", "fov"}: close on him as he plants the staff, wide as the
## mountain rises and falls, and close again on the two after. side is level and
## points from the fight to the camera that was watching it.
static func camera(t: float, state: Dictionary, rules: Dictionary, height: float,
		side: Vector3) -> Dictionary:
	var spots: Dictionary = places(state, rules, side)
	var from: Vector3 = spots.from
	var to: Vector3 = spots.to
	var across: Vector3 = spots.across
	var way: Vector3 = spots.way
	if t < float(GROW):
		var head: Vector3 = from + Vector3.UP * height * 0.7 + way * 0.3
		return {"from": head + across * lerpf(3.1, 2.8, t / GROW) + way * 0.5 + Vector3.UP * 0.1,
				"to": head, "fov": 34.0}
	if t < float(EASED):
		var middle: Vector3 = (from + to) * 0.5
		# It rises with the staff, and comes down after the peak.
		var up: float = smoothstep(float(GROW), float(GROW) + 100.0, t) \
				- smoothstep(float(DROP), float(LAND), t)
		var far: float = 7.5 + from.distance_to(to)
		return {"from": middle + across * far + Vector3.UP * 1.3,
				"to": middle + Vector3.UP * lerpf(1.3, 2.9, up), "fov": 42.0}
	var rest: Vector3 = spots.rest
	var between: Vector3 = (to + rest) * 0.5 + Vector3.UP * 0.8
	return {"from": between + across * lerpf(3.6, 3.2, (t - EASED) / 58.0) + Vector3.UP * 0.4,
			"to": between, "fov": 34.0}
