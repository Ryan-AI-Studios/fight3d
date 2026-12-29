# The poses of Up You Go: the winner's figures from his stroll to the staff
# across his shoulders, and the beaten one swaying, hung over the tip and sat on
# the moon. The beaten one may be either fighter.
extends RefCounted

const Scene := preload("res://view/final/moon_scene.gd")
const BodyPose := preload("res://view/body_pose.gd")
const Strike := preload("res://view/monkey/monkey_strike.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")

## Sitting, the hips are this part of the height above the feet's point.
const SEAT: float = 0.4
## How far round the column the hand is, from facing him toward facing us.
const ROUND: float = 1.0
## How far off the stone the knuckles are drawn back to knock.
const BACK: float = 0.26
## When he lets the yawn's hand drop and draws the other back to knock.
const DRAWS_BACK: int = 238
## Ticks his hand takes from the staff to where the watching has it.
const LETS_GO: float = 19.0


static func swaying(t: float, rules: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = BodyPose.of("stagger", 8.0 + sin(t * 0.09) * 3.0, rules, height)
	pose.merge({"lean": 0.25 + 0.1 * sin(t * TAU / 70.0), "hip": height * 0.42, "slack": true}, true)
	return pose


## What is laid over the sway as the tip takes him, lift from 0 to 1.
static func folding(lift: float, height: float) -> Dictionary:
	var hip: float = height * lerpf(0.42, Scene.BELT, lift)
	# The feet leave the floor and trail behind.
	return {"lean": lerpf(0.25, 2.05, lift), "hip": hip,
			"feet": [Vector3(-0.38 * lift, maxf(hip - height * 0.47, 0.03), -0.14),
					Vector3(-0.56 * lift, maxf(hip - height * 0.4, 0.03), 0.14)]}


## Over the tip like washing over a line: trunk and arms hang on one side, the
## legs on the other.
static func hung(height: float, monkey: bool) -> Dictionary:
	var hip: float = height * Scene.BELT
	var pose: Dictionary = {"lean": 2.05, "hip": hip, "nod": -0.45, "balance": 1.0,
			"hand": Vector3(0.72, hip - height * 0.5, 0.16),
			"off_hand": Vector3(0.58, hip - height * 0.52, -0.16),
			"blade": Vector3(0.1, -1.0, 0.0),
			"feet": [Vector3(-0.38, hip - height * 0.46, -0.14),
					Vector3(-0.56, hip - height * 0.4, 0.14)]}
	return _either(pose, monkey)


## On the edge with his legs over it: down and up say how far he has looked
## down, and then up.
static func sitting(height: float, down: float, up: float, monkey: bool) -> Dictionary:
	var hip: float = height * SEAT
	var looks: float = down * (1.0 - up)
	var pose: Dictionary = {"lean": 0.08 + 0.3 * looks - 0.2 * up, "hip": hip,
			"nod": 0.65 * looks - 0.55 * up, "balance": 1.0,
			"hand": Vector3(-0.08, hip + 0.04, 0.3), "off_hand": Vector3(-0.08, hip + 0.04, -0.3),
			"blade": Vector3(0.9, -0.2, 0.3),
			"feet": [Vector3(0.42, hip - height * 0.3, -0.16),
					Vector3(0.54, hip - height * 0.24, 0.16)]}
	return _either(pose, monkey)


# The feet are always placed: the stagger under these poses has placed them, and
# that would win over bent legs. The staff fighter takes the hands for his own,
# with no staff in them.
static func _either(pose: Dictionary, monkey: bool) -> Dictionary:
	pose.merge({"yaw": 0.0, "tilt": 0.0, "drive": 0.0, "sway": 0.0, "recline": 0.0}, true)
	if monkey:
		pose.merge({"monkey": true, "rides": true, "grip": 0.0}, true)
	return pose


static func _figure(over: Dictionary) -> Dictionary:
	return Strike._ready_pose().merged({"dir": Vector3.UP, "grip": 0.0, "grip2": 0.3, "free": 1.0,
			"glance": 0.0, "drive": 0.0, "yaw": 0.0}, true).merged(over, true)


static func _to(from: Dictionary, to: Dictionary, t: float, start: float, end: float) -> Dictionary:
	return Strike._blend(from, to, smoothstep(start, end, t), "straight")


## A point this far out from the column's stone, in his own space as he stands
## facing us and in the figures' measure: the column is on his right, and the
## point is round toward us, where the hand is seen against it. shrunk is how far
## the stone has thinned, which the hand on it follows.
static func _stone(height: float, out: float, shrunk: float = 0.0) -> Vector3:
	var scale: float = height / MonkeyPose.TALL
	var far: float = Scene.radius(shrunk) + out
	var middle: Vector2 = Scene.COLUMN * Scene.part(shrunk)
	return Vector3(-middle.y + far * sin(ROUND), height * 0.68,
			middle.x - far * cos(ROUND)) / scale


## The winner's pose. other is the beaten one's height.
static func striker(t: float, height: float, spots: Dictionary, other: float) -> Dictionary:
	var scale: float = height / MonkeyPose.TALL
	var feet: Array = [Vector3(0.18, 0.031, -0.22), Vector3(-0.2, 0.031, 0.22)]
	var strolling: Dictionary = _figure({"hand": Vector3(0.12, 0.8, 0.42),
			"claw": Vector3(0.0, 0.6, -0.34), "hip": 0.6, "lean": 0.08,
			"tail": Vector3(-0.3, 0.3, 1.7), "feet": feet})
	var sliding: Dictionary = strolling.merged({"claw": Vector3(0.22, 0.72, -0.2), "hip": 0.5,
			"lean": 0.28}, true)
	var tapping: Dictionary = sliding.merged({"claw": Vector3(0.5, 0.82, -0.02), "hip": 0.54}, true)
	var watching: Dictionary = strolling.merged({"recline": 0.4, "lean": -0.12,
			"claw": Vector3(0.28, 1.34, -0.14), "hip": 0.62}, true)
	# A hand flat on the stone, his weight toward it.
	var leaning: Dictionary = _figure({"hand": _stone(height, 0.02),
			"claw": Vector3(0.05, 0.62, -0.34), "hip": 0.6, "lean": -0.04, "tilt": 0.1,
			"tail": Vector3(-0.2, 0.7, 1.6),
			"feet": [Vector3(0.1, 0.031, -0.16), Vector3(-0.04, 0.031, 0.2)]})
	# The other hand before his mouth, his head back.
	var yawning: Dictionary = leaning.merged({"claw": Vector3(0.22, 1.18, -0.03), "recline": 0.3,
			"hip": 0.63, "lean": -0.12}, true)
	var knocking: Dictionary = leaning.merged({"glance": -0.7,
			"tilt": 0.05}, true)
	# Across his shoulders, an arm hung over each end.
	var shouldered: Dictionary = _figure({"hand": Vector3(-0.08, 1.2, 0.44),
			"claw": Vector3(-0.08, 1.2, -0.44), "dir": Vector3(0.0, 0.0, 1.0), "grip": 0.44,
			"grip2": -0.44, "free": 0.0, "hip": 0.62, "lean": 0.0, "tail": Vector3(-0.4, 0.5, 1.5),
			"feet": feet})
	var figure: Dictionary = strolling
	if t >= float(Scene.UNDER_FROM):
		figure = _to(strolling, sliding, t, Scene.UNDER_FROM, Scene.UNDER)
	if t >= float(Scene.TAP) - 6.0:
		figure = _to(sliding, tapping, t, Scene.TAP - 6.0, Scene.TAP)
	if t >= float(Scene.TAP) + 2.0:
		figure = _to(tapping, sliding, t, Scene.TAP + 2.0, Scene.TAP + 8.0)
	if t >= float(Scene.LAUNCH):
		figure = _to(sliding, watching, t, Scene.LAUNCH, Scene.LAUNCH + 16.0)
	if t >= float(Scene.GROUND):
		figure = _to(leaning, yawning, t, Scene.YAWN, Scene.YAWN + 13.0)
	if t >= float(DRAWS_BACK):
		figure = _to(yawning, knocking, t, DRAWS_BACK, DRAWS_BACK + 13.0)
		# Drawn back, two raps, the second left resting on the stone for the beat.
		var out_at: float = lerpf(0.02, BACK, smoothstep(float(DRAWS_BACK), Scene.KNOCK - 5.0, t))
		var touch: float = maxf(smoothstep(Scene.KNOCK - 5.0, float(Scene.KNOCK), t)
				- smoothstep(Scene.KNOCK + 2.0, Scene.KNOCK + 7.0, t),
				smoothstep(Scene.KNOCK + 7.0, Scene.KNOCK + 12.0, t))
		figure.hand = _stone(height, lerpf(out_at, 0.0, touch), Scene.shrunk(t))
	if t >= float(Scene.SHRUNK):
		# From the hand as it rests, on the stone.
		var resting: Dictionary = knocking.merged({"hand": _stone(height, 0.0, 1.0)}, true)
		figure = _to(resting, shouldered, t, Scene.SHRUNK, Scene.SHOULDERED)
	var nod: float = 0.0
	# He looks up at the other, then at us.
	if t < float(Scene.LAUNCH) + 16.0:
		var across := Vector3(-(spots.way as Vector3).z, 0.0, (spots.way as Vector3).x)
		var us: float = -signf((spots.side as Vector3).dot(across))
		if t < float(Scene.LAUNCH):
			var up: float = smoothstep(float(Scene.UNDER), float(Scene.GLANCE), t) \
					- smoothstep(float(Scene.GLANCE), float(Scene.GLANCE) + 6.0, t)
			figure.recline = 0.3 * up
		# Back from us as his body comes round to watch.
		figure.glance = us * 0.9 * (smoothstep(float(Scene.GLANCE), float(Scene.GLANCE) + 7.0, t)
				- smoothstep(float(Scene.LAUNCH), float(Scene.LAUNCH) + 16.0, t))
	elif t >= float(Scene.GROUND):
		nod = -0.4 * (smoothstep(float(Scene.YAWN), float(Scene.YAWN) + 13.0, t)
				- smoothstep(float(DRAWS_BACK), float(DRAWS_BACK) + 13.0, t))
	var out: Dictionary = Strike._out(figure, height)
	out.merge({"monkey": true, "tip": 0.0, "spin": 0.0, "lift": 0.0, "nod": nod,
			"rides": t >= float(Scene.LAUNCH) and t < float(Scene.SHRUNK)}, true)
	if t >= float(Scene.UNDER_FROM) and t < float(Scene.LAUNCH):
		# The staff from the floor to the other's belt, held where his hand meets it.
		var along: Vector3 = _under(spots, other)[1]
		var come: float = smoothstep(float(Scene.UNDER_FROM), float(Scene.UNDER), t)
		out.hand = (out.hand as Vector3).lerp(_under(spots, other)[0], come)
		out.blade = (out.blade as Vector3).slerp(along, come)
		out.grip = lerpf(out.get("grip", 0.0), -0.25, come)
		out.length = MonkeyPose.HALF - float(out.grip)
	elif not out.rides:
		out.length = MonkeyPose.HALF - float(figure.grip)
	if t >= float(Scene.LAUNCH) and t < float(Scene.LAUNCH) + LETS_GO:
		out.hand = (_under(spots, other)[0] as Vector3).lerp(out.hand,
				smoothstep(float(Scene.LAUNCH), Scene.LAUNCH + LETS_GO, t))
	out.grip = out.get("grip", float(figure.grip) * scale)
	return out


# [where his hand holds the staff that is under the other's belt, the way the
# staff points], in his own space.
static func _under(spots: Dictionary, other: float) -> Array[Vector3]:
	var down: Array[Vector3] = Scene.laid(spots, other)
	var into := Basis(Vector3.UP, -Scene.facing(spots.way))
	var foot: Vector3 = into * (down[0] - (spots.winner as Vector3))
	var tip: Vector3 = into * (down[1] - (spots.winner as Vector3))
	var along: Vector3 = (tip - foot).normalized()
	return [foot + along * (tip.distance_to(foot) - MonkeyPose.HALF - 0.25), along]
