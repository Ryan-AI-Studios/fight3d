# The sweep as a turn of the whole body. The pelvis goes round first and carries
# the leg, finishing later than the leg does, with the chest dragged after it,
# the pelvis shifting onto the sitting leg and the sword going the opposite way.
# See kick_pose.gd for keys.
extends RefCounted

## Where the ball of the standing foot stays, and how far ahead of its ankle
## that is.
const BALL := Vector3(0.47, 0.031, -0.22)
const TO_BALL: float = 0.11
## Hip joint to ankle of the straight leg.
const LONG: float = 0.803


## The whole kick from standing to standing, as times and poses. swing is when
## the wind-up is done, and start and end bound the live ticks.
static func track(ready: Dictionary, swing: float, start: float, end: float,
		rest: float) -> Array:
	# [sweeping leg's angle from the front, hips' turn, shoulders' turn, hip
	# height, hips forward, hips over, standing foot's turn, sword hand, blade]
	var wound: Dictionary = _pose(ready, 2.2, -0.65, -0.45, 0.42, -0.04, 0.02, -0.5,
			Vector3(0.56, 0.62, 0.08), Vector3(0.75, 0.4, -0.5))
	var led: Dictionary = _pose(ready, 1.98, -0.2, -0.38, 0.39, -0.01, -0.01, -0.3,
			Vector3(0.58, 0.54, 0.2), Vector3(0.8, 0.4, -0.35))
	var low: Dictionary = _pose(ready, 0.9, 0.15, -0.12, 0.355, 0.04, -0.05, 0.05,
			Vector3(0.36, 0.6, 0.46), Vector3(0.1, 0.5, 0.8))
	var struck: Dictionary = _pose(ready, 0.45, 0.3, 0.05, 0.37, 0.06, -0.07, 0.2,
			Vector3(0.22, 0.68, 0.4), Vector3(-0.4, 0.4, 0.75))
	var done: Dictionary = _pose(ready, -0.35, 0.65, 0.55, 0.42, 0.07, -0.08, 0.55,
			Vector3(0.2, 0.76, 0.2), Vector3(-0.85, 0.35, 0.35))
	done.balance = 0.45
	done.off_hand = Vector3(0.35, 0.35, -0.5)
	var on: Dictionary = _made(done, {"sweep": -0.75, "twist": 0.8, "yaw": 0.0})
	var turned: Dictionary = _made(ready, {"twist": -0.35, "yaw": 0.1, "hip": 0.68, "lean": 0.35,
			"hand": wound.hand, "blade": wound.blade})
	var folded: Dictionary = _made(wound, {"twist": -0.55, "feet":
			[wound.feet[0], Vector3(-0.32, 0.05, 0.25)]})
	folded.erase("sweep")
	wound.feet = [wound.feet[0], on_arc(wound)]
	on.feet = [on.feet[0], on_arc(on)]
	# The leg comes in under the hips, which turn on a little and then unwind.
	var drawn: Dictionary = _made(done, {"twist": 0.9, "yaw": -0.1, "pivot": 0.3, "hip": 0.44,
			"lean": 0.85, "sway": -0.04, "balance": 0.0,
			"feet": [Vector3(0.34, 0.031, -0.22), Vector3(0.14, 0.24, -0.15)]})
	drawn.erase("sweep")
	var tucked: Dictionary = _made(drawn, {"twist": 0.45, "yaw": 0.05, "pivot": 0.1, "hip": 0.55,
			"lean": 0.5, "drive": 0.0, "sway": 0.0, "kneeup": 0.5, "hand": ready.hand,
			"blade": ready.blade, "feet": [Vector3(0.18, 0.031, -0.16), Vector3(0.0, 0.1, 0.07)]})
	var first: float = minf(2.0, swing * 0.3)
	var second: float = minf(maxf(minf(swing - 2.0, 7.0), first + 0.5), lerpf(first, swing, 0.8))
	# Kept in order however short the wind-up.
	var gap: float = maxf(start - swing, 0.0)
	return [[0.0, ready], [first, turned], [second, folded], [swing, wound], [swing + minf(1.5, gap * 0.35), led],
			[start - minf(1.0, gap * 0.25), low], [start, struck], [end, done], [end + rest * 0.2, on],
			[end + rest * 0.42, drawn], [end + rest * 0.65, tucked], [end + rest, ready]]


static func _pose(ready: Dictionary, angle: float, twist: float, shoulders: float, hip: float,
		drive: float, sway: float, pivot: float, hand: Vector3, blade: Vector3) -> Dictionary:
	var pose: Dictionary = _made(ready, {"sweep": angle, "twist": twist, "yaw": shoulders - twist,
			"hip": hip, "drive": drive, "sway": sway, "pivot": pivot, "hand": hand, "blade": blade,
			"kneeup": 1.0, "lean": 1.05, "tilt": -0.2, "balance": 1.0,
			"off_hand": Vector3(0.42, 0.07, -0.4)})
	pose.feet = [standing(pivot), Vector3.ZERO]
	pose.feet[1] = on_arc(pose)
	return pose


static func _made(from: Dictionary, changes: Dictionary) -> Dictionary:
	var pose: Dictionary = from.duplicate()
	pose.merge(changes, true)
	return pose


## The standing ankle when its foot is turned this far about its ball.
static func standing(pivot: float) -> Vector3:
	return BALL - Basis(Vector3.UP, pivot) * Vector3(TO_BALL, 0.0, 0.0)


## The sweeping ankle, skimming the floor with the leg straight from where the
## turned hips put its joint.
static func on_arc(pose: Dictionary) -> Vector3:
	var joint := Vector3(pose.drive, pose.hip, pose.sway) \
			+ Basis(Vector3.UP, pose.twist) * Vector3(0.0, 0.0, 0.105)
	var up: float = joint.y - 0.085
	var out: float = sqrt(maxf(LONG * LONG - up * up, 0.0))
	return Vector3(joint.x + cos(pose.sweep) * out, 0.085, joint.z + sin(pose.sweep) * out)
