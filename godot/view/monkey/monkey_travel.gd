# The moves in which his whole body goes somewhere: over the floor in a roll or
# a tumble, over his planted staff, or off into the air and down again. The
# rules say nothing of any of it; this is only what is seen. "tick" counts as
# the move tables do, from 1. Poses are as monkey_strike.gd has them.
extends RefCounted

const Units := preload("res://view/units.gd")

const HALF: float = 0.9
## Legs drawn up, as thigh and shin angles: tight, and looser.
const BALL: Array = [Vector2(2.1, -2.5), Vector2(1.9, -2.4)]
## Sitting on his heels, on the way into the ball and out of it.
const SQUAT: Array = [Vector2(1.5, -2.2), Vector2(1.2, -2.2)]
const LOOSE: Array = [Vector2(1.3, -1.3), Vector2(0.5, -1.1)]

## For each move that leaves the floor: how high he is drawn and how low his
## hips are, at ticks of the move. Between them he goes smoothly.
const FLIGHTS: Dictionary = {
	"Monkey Leap": {
		"high": [[8, 0.0], [23, 0.7], [27, 0.62], [34, 0.0]],
		"hip": [[1, 0.6], [5, 0.34], [8, 0.34], [13, 0.62], [30, 0.62], [34, 0.36], [37, 0.36], [46, 0.6]]},
	"Mountain Fall": {
		"high": [[10, 0.0], [22, 0.85], [31, 0.0]],
		"hip": [[1, 0.6], [7, 0.38], [10, 0.38], [15, 0.64], [27, 0.62], [31, 0.32], [36, 0.32], [57, 0.6]]},
}


static func curve(points: Array, tick: float) -> float:
	var last: Array = points[0]
	for point: Array in points:
		if tick <= point[0]:
			var part: float = clampf((tick - last[0]) / maxf(point[0] - last[0], 1.0), 0.0, 1.0)
			return lerpf(last[1], point[1], smoothstep(0.0, 1.0, part))
		last = point
	return last[1]


## How much higher than the node the body of an up move is drawn, so that with
## what the rules lift the node he is as high as his flight says.
static func offset(move: Dictionary, rules: Dictionary, time: float) -> float:
	var high: float = curve(FLIGHTS[move.name].high, time + 1.0)
	var up: float = float(rules.combat.up_height) / Units.METER
	var from: int = rules.combat.up_off_ground_from
	var last: int = int(move.start) + int(move.live) - 1
	var tick: int = int(floorf(time))
	var stepped: float = up * lerpf(float(tick >= from and tick <= last),
			float(tick + 1 >= from and tick + 1 <= last), time - tick)
	return high - stepped


## Puts an up move's legs and hips where its flight has them. off is what the
## body is raised by, node how high the rules have lifted the node.
static func fly(shape: Dictionary, move: Dictionary, time: float, off: float, node: float) -> void:
	var tick: float = time + 1.0
	var high: float = curve(FLIGHTS[move.name].high, tick)
	var tucked: float = clampf(high / 0.25, 0.0, 1.0)
	var drive: float = shape.get("drive", 0.0)
	shape.hip = curve(FLIGHTS[move.name].hip, tick)
	var feet: Array[Vector3] = []
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var down := Vector3(drive - 0.3 * side, 0.031 - node, 0.22 * side)
		var up := Vector3(drive - 0.19 * side, 0.3 + off, 0.21 * side)
		feet.append(down.lerp(up, tucked))
	shape.feet = feet
	shape.lift = float(shape.get("lift", 0.0)) + off


# How far a turning body has left its feet for its ball: nothing at either end.
static func _balled(part: float) -> float:
	return minf(smoothstep(0.0, 0.25, part), smoothstep(0.0, 0.25, 1.0 - part))


# The pose turned about the middle, the node's point, with the legs drawn up.
static func _turned(pose: Dictionary, turn: float, x: float, legs: Array, z: float = 0.0) -> void:
	pose.erase("feet")
	pose.turn = turn
	pose.middle = Vector3(x, 0.6, z)
	pose.legs = legs
	pose.grounded = true


## Shoulder Roll: down and tucked, once over on his back along the floor, out
## of it low and up into the belly with the shoulder.
static func shoulder(time: float, move: Dictionary, ready: Dictionary,
		target: Vector3) -> Dictionary:
	var tick: float = time + 1.0
	var last: float = float(move.start) + float(move.live) - 1.0
	var total: float = move.total
	var reach: float = maxf(target.x - 0.42, 0.0)
	var drawn: Array = [Vector3(0.12, 0.031, -0.14), Vector3(-0.12, 0.031, 0.14)]
	var crouch: Dictionary = ready.merged({"hip": 0.34, "lean": 1.1, "glance": 0.9, "feet": drawn,
			"hand": Vector3(-0.2, 0.5, 0.34), "dir": Vector3(1.0, 0.0, 0.0), "grip": 0.1,
			"grip2": -0.25, "tail": Vector3(0.8, 0.0, 1.6)}, true)
	if tick <= 5.0:
		return _between(ready, crouch, smoothstep(0.0, 1.0, (tick - 1.0) / 4.0))
	if tick <= 17.0:
		var part: float = (tick - 5.0) / 12.0
		var pose: Dictionary = crouch.duplicate()
		var x: float = reach * 0.82 * part
		var curled: float = minf(smoothstep(0.0, 0.3, part), smoothstep(0.0, 0.3, 1.0 - part))
		_turned(pose, -TAU * part, x, [(SQUAT[0] as Vector2).lerp(BALL[0], curled),
				(SQUAT[1] as Vector2).lerp(BALL[1], curled)])
		pose.drive = -0.12 * curled
		# Off his planted feet at the start and back onto them at the end.
		pose.ball = _balled(part)
		pose.planted = drawn if part < 0.5 else [
				Vector3(reach * 0.82 + 0.14, 0.031, -0.2), Vector3(reach * 0.82 - 0.22, 0.031, 0.22)]
		pose.hip = lerpf(0.34 if part < 0.5 else 0.4, lerpf(0.66, 0.9, curled), pose.ball)
		pose.lean = lerpf(1.1, lerpf(1.2, 1.95, curled), pose.ball)
		# The stand-in's torso is rigid, so it is shortened to roll round: by up to
		# 35% of hips to neck (stand_in_monkey.gd), easing in over ticks 6 to 8,
		# in full from 9 to 13 and out over 14 to 16. A real spine cannot get
		# shorter: a finished model should round its back here instead.
		pose.tuck = curled
		# Over the one shoulder.
		pose.tilt = 0.3 * curled
		# Alongside him and level, not turning with him.
		var held: Vector3 = Vector3(-0.2, 0.5, 0.34) if part < 0.5 else Vector3(reach - 0.55, 0.55, 0.36)
		pose.world_staff = [held.lerp(Vector3(x - 0.25, 0.42, 0.34), pose.ball), Vector3(1.0, 0.0, 0.0)]
		return pose
	var out: Dictionary = crouch.merged({"drive": reach * 0.82, "hip": 0.4,
			"hand": Vector3(reach - 0.55, 0.55, 0.36),
			"feet": [Vector3(reach * 0.82 + 0.14, 0.031, -0.2), Vector3(reach * 0.82 - 0.22, 0.031, 0.22)]},
			true)
	var drive: float = target.x - 0.22
	var hit: Dictionary = out.merged({"drive": drive, "hip": clampf(target.y - 0.34, 0.45, 0.78),
			"lean": 0.95, "yaw": -0.2, "glance": 0.2, "hand": Vector3(drive - 0.4, 0.75, 0.38),
			"feet": [Vector3(drive + 0.12, 0.031, -0.2), Vector3(drive - 0.55, 0.031, 0.24)]}, true)
	if tick <= float(move.start):
		return _between(out, hit, pow((tick - 17.0) / maxf(float(move.start) - 17.0, 1.0), 1.3))
	if tick <= last:
		return hit
	var rest: Dictionary = crouch.merged({"feet": [Vector3(0.2, 0.031, -0.2),
			Vector3(-0.2, 0.031, 0.2)], "lean": 0.8, "hip": 0.36, "drive": 0.0}, true)
	var back: float = total - 7.0
	if tick <= back:
		return _between(hit, rest, smoothstep(0.0, 1.0, (tick - last) / maxf(back - last, 1.0)))
	return _between(rest, ready, smoothstep(0.0, 1.0, (tick - back) / maxf(total - back, 1.0)))


## Tumbling Swing before its swing: hands and staff first, over high and fast,
## legs loose and open again by the end. swung is the pose the swing has here.
## slower spreads the turn over three ticks more and opens the legs less, so no
## foot moves much over 0.36 m in a tick.
static func tumble(time: float, ready: Dictionary, swung: Dictionary,
		slower: bool = false) -> Dictionary:
	var tick: float = time + 1.0
	var over: float = 16.0 if slower else 13.0
	var opening := Vector2(0.3, 0.9) if slower else Vector2(0.25, 0.55)
	var loose: float = 0.4 if slower else 1.0
	if tick >= over + 1.0:
		return swung
	var reaching: Dictionary = ready.merged({"hip": 0.55, "lean": 0.9, "drive": 0.15,
			"hand": Vector3(0.62, 1.0, 0.28), "dir": Vector3(0.0, 0.0, -1.0), "grip": 0.25,
			"grip2": -0.25, "tail": Vector3(0.3, 0.0, 1.2),
			"feet": [Vector3(0.25, 0.031, -0.2), Vector3(-0.3, 0.031, 0.22)]}, true)
	if tick <= 2.0:
		return _between(ready, reaching, tick - 1.0)
	# Between its last tick and the next it stays there until the swing has it.
	var part: float = minf((tick - 2.0) / (over - 2.0), 1.0)
	var pose: Dictionary = reaching.duplicate()
	var x: float = float(swung.get("drive", 0.0)) * 0.6 * part
	var opened: float = smoothstep(opening.x, opening.y, part) * loose
	_turned(pose, -TAU * part, x, [(BALL[0] as Vector2).lerp(LOOSE[0], opened),
			(BALL[1] as Vector2).lerp(LOOSE[1], opened)])
	# Shortened as in the roll, by less: up to 21% about tick 7, none at its ends.
	pose.tuck = 0.6 * sin(PI * part)
	pose.ball = _balled(part)
	pose.planted = reaching.feet if part < 0.5 else swung.feet
	pose.hip = lerpf(0.55, 0.72, pose.ball)
	pose.lean = lerpf(0.9, 0.3, part)
	# He flies over, clear of the floor at the middle of the turn.
	pose.hop = 0.3 * sin(PI * part)
	return _between_turned(pose, swung, smoothstep(0.0, 1.0, (part - 0.75) / 0.25))


# Out of the turn the staff and arms go over to the swing's.
static func _between_turned(pose: Dictionary, to: Dictionary, part: float) -> Dictionary:
	# The distance covered is the middle's here, not the hips' as well.
	pose.drive = lerpf(pose.get("drive", 0.0), 0.0, part)
	for key: String in ["grip", "grip2", "yaw", "twist", "hip", "lean"]:
		pose[key] = lerpf(pose.get(key, 0.0), to.get(key, 0.0), part)
	pose.tail = (pose.tail as Vector3).lerp(to.tail, part)
	pose.middle.x = lerpf(pose.middle.x, to.get("drive", 0.0), part)
	pose.hand = (pose.hand as Vector3).lerp(to.hand, part)
	var one: Vector3 = (pose.dir as Vector3).normalized()
	var two: Vector3 = (to.dir as Vector3).normalized()
	pose.dir = one.slerp(two, part) if one.dot(two) > -0.999 else two
	return pose


## Millwheel's gathering: the staff goes once round before him like a wheel,
## held at its middle, and ends out to the side it is swung from.
static func wheel(time: float, pose: Dictionary) -> Dictionary:
	var tick: float = time + 1.0
	if tick <= 3.0 or tick >= 20.0:
		return pose
	var held: float = minf(clampf((tick - 3.0) / 3.0, 0.0, 1.0), clampf((20.0 - tick) / 5.0, 0.0, 1.0))
	var round_to: float = TAU * clampf((tick - 5.0) / 10.0, 0.0, 1.0)
	var spun: Dictionary = pose.duplicate()
	var middle := Vector3(0.55, 1.0, 0.04)
	spun.dir = Vector3(0.0, sin(round_to), cos(round_to))
	spun.grip = 0.0
	spun.grip2 = 0.14
	spun.hand = middle
	return _between(pose, spun, held)


## Vaulting Kick: a run, the staff's end set down ahead, up and over it, both
## feet out, and down again. The end stays on one spot while it carries him.
static func vault(time: float, move: Dictionary, ready: Dictionary,
		target: Vector3) -> Dictionary:
	var tick: float = time + 1.0
	var start: float = move.start
	var last: float = start + float(move.live) - 1.0
	var total: float = move.total
	var travel: float = float(move.travel) / Units.METER
	var run: Dictionary = ready.merged({"hip": 0.55, "lean": 0.45, "glance": 0.0,
			"hand": Vector3(0.1, 1.05, 0.2), "dir": Vector3(0.75, -0.65, -0.1).normalized(),
			"grip": -0.35, "grip2": -0.7, "free": 0.0, "tail": Vector3(0.2, 0.0, 0.8)}, true)
	var drive: float = target.x - 0.6
	var high: float = clampf(target.y + 0.35, 1.0, 1.5)
	# His hands go with him.
	var over: Dictionary = run.merged({"drive": drive * 0.55, "hip": high, "lean": -0.2,
			"hand": Vector3(drive * 0.55 + 0.15, high + 0.3, 0.2),
			"feet": [Vector3(drive * 0.55 + 0.15, high - 0.4, -0.14),
			Vector3(drive * 0.55 - 0.05, high - 0.5, 0.14)]}, true)
	var struck: Dictionary = run.merged({"drive": drive, "hip": target.y + 0.06, "lean": -0.85,
			"hand": Vector3(drive - 0.2, target.y + 0.35, 0.3),
			"feet": [target + Vector3(-0.05, 0.02, -0.1), target + Vector3(-0.05, -0.02, 0.1)]}, true)
	var landed: Dictionary = run.merged({"drive": drive * 0.8, "hip": 0.34, "lean": 0.5,
			"hand": Vector3(drive * 0.8 + 0.1, 0.8, 0.25),
			"feet": [Vector3(drive * 0.8 + 0.3, 0.031, -0.22), Vector3(drive * 0.8 - 0.3, 0.031, 0.22)]},
			true)
	var pose: Dictionary
	if tick <= 10.0:
		pose = run.duplicate()
		var stride: float = (tick - 1.0) / 9.0 * TAU
		var feet: Array = []
		for i: int in 2:
			var swing: float = sin(stride + PI * i)
			feet.append(Vector3(0.3 * swing, 0.031 + 0.14 * maxf(cos(stride + PI * i), 0.0),
					0.2 * (i * 2 - 1)))
		pose.feet = feet
	elif tick <= 18.0:
		var part: float = (tick - 10.0) / 8.0
		# Where the stride ends, one foot still up.
		var last_step: Dictionary = run.merged({"feet": [Vector3(0.0, 0.171, -0.2),
				Vector3(0.0, 0.031, 0.2)]}, true)
		pose = _between(last_step, over, pow(part, 1.2))
	elif tick <= start:
		pose = _between(over, struck, (tick - 18.0) / maxf(start - 18.0, 1.0))
	elif tick <= last:
		pose = struck.duplicate()
	elif tick <= 36.0:
		pose = _between(struck, landed, smoothstep(0.0, 1.0, (tick - last) / maxf(36.0 - last, 1.0)))
	else:
		return _between(landed, ready, smoothstep(0.0, 1.0, (tick - 36.0) / maxf(total - 36.0, 1.0)))
	if tick < 7.0:
		return pose
	# The spot is chosen when the end is set down, and he travels on past it.
	var gone: float = travel * (clampf(tick / start, 0.0, 1.0) - 10.0 / start)
	var spot := Vector3(clampf(target.x * 0.5 + 0.3, 0.9, 1.45) - gone, 0.03, -0.12)
	var hand := Vector3(float(pose.get("drive", 0.0)) + 0.12, float(pose.hip) + 0.5, 0.14)
	var span: float = clampf(hand.distance_to(spot), 0.5, 1.75)
	hand = spot + (hand - spot).normalized() * span
	var set_down: float = clampf((tick - 7.0) / 3.0, 0.0, 1.0)
	var lifted: float = clampf((tick - last) / 4.0, 0.0, 1.0)
	var held: float = set_down * (1.0 - lifted)
	var planted: Dictionary = pose.duplicate()
	planted.hand = hand
	planted.dir = (spot - hand).normalized()
	planted.grip = HALF - span
	planted.grip2 = maxf(planted.grip - 0.3, -HALF)
	for key: String in ["grip", "grip2"]:
		pose[key] = lerpf(pose[key], planted[key], held)
	pose.hand = (pose.hand as Vector3).lerp(planted.hand, held)
	pose.dir = (pose.dir as Vector3).normalized().slerp(planted.dir, held)
	return pose


static func _between(from: Dictionary, to: Dictionary, part: float) -> Dictionary:
	var pose: Dictionary = to.duplicate()
	for key: String in ["grip", "grip2", "free", "hip", "drive", "sway", "lean", "yaw", "twist",
			"look", "recline", "tilt", "glance"]:
		pose[key] = lerpf(from.get(key, 0.0), to.get(key, 0.0), part)
	for key: String in ["hand", "claw", "tail"]:
		pose[key] = (from[key] as Vector3).lerp(to[key], part)
	var one: Vector3 = (from.dir as Vector3).normalized()
	var two: Vector3 = (to.dir as Vector3).normalized()
	pose.dir = one.slerp(two, part) if one.dot(two) > -0.999 else two
	if from.has("feet") and to.has("feet"):
		pose.feet = [(from.feet[0] as Vector3).lerp(to.feet[0], part),
				(from.feet[1] as Vector3).lerp(to.feet[1], part)]
	return pose
