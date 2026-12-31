# The two kicks off the floor, each as times and poses. See kick_pose.gd for keys.
extends RefCounted

## Where the flying knee's striking knee is when nothing moves it.
const KNEE := Vector2(0.564, 0.937)
## The farthest the leap is carried toward him, and how much farther for one who
## can still be hit, which begins with the crouch so that no tick carries more.
const CARRY: float = 0.55
const FARTHER: float = 0.24


## A crouch with the arms drawn down and back, a push off as they swing up, the
## body long for a moment with the legs trailing, then the knee driven up past
## the hips with its foot drawn in under it, the trunk upright and the other leg
## hanging long. It lands on bent legs.
static func flying_knee(ready: Dictionary, chest: Vector3, start: float, end: float,
		rest: float, then: Vector3, can: float) -> Array:
	var crouch: Dictionary = _made(ready, {"hip": 0.64, "lean": 0.42,
			"feet": [Vector3(0.04, 0.031, -0.105), Vector3(-0.14, 0.031, 0.105)],
			"hand": Vector3(-0.22, 0.72, 0.32), "blade": Vector3(-0.85, -0.3, 0.35)})
	var push: Dictionary = _made(crouch, {"hip": 0.69, "lean": 0.18,
			"feet": [Vector3(-0.02, 0.031, -0.105), Vector3(-0.1, 0.031, 0.105)],
			"hand": Vector3(0.28, 1.12, 0.3), "blade": Vector3(0.5, 0.75, 0.3)})
	var long: Dictionary = _made(push, {"hip": 0.87, "lean": 0.04, "toe": 1.0,
			"feet": [Vector3(-0.2, 0.12, -0.105), Vector3(-0.12, 0.09, 0.105)],
			"hand": Vector3(0.14, 1.62, 0.3), "blade": Vector3(-0.15, 0.98, 0.15)})
	var struck: Dictionary = _made(long, {"hip": 0.79, "lean": 0.0, "drive": 0.18,
			"feet": [Vector3(-0.1, 0.031, -0.1), Vector3(0.43, 0.565, 0.1)],
			"hand": Vector3(-0.2, 1.15, 0.4), "blade": Vector3(-0.6, 0.8, 0.2)})
	# The legs reach for the floor before the body comes down on them.
	var reaching: Dictionary = _made(struck, {"hip": 0.79, "drive": 0.06, "toe": 0.3,
			"feet": [Vector3(0.0, 0.031, -0.11), Vector3(0.12, 0.08, 0.11)]})
	# The step to an opponent farther off begins with the leap and is taken back
	# only once the body is down, so that no one tick carries much of either.
	# Held long, he still drifts on toward one farther off.
	var later: Dictionary = long.duplicate()
	_to_chest(struck, [crouch, push, long, later], reaching, chest, then, can)
	var landed: Dictionary = _made(ready, {"hip": 0.62, "lean": 0.3,
			"feet": [Vector3(0.14, 0.031, -0.12), Vector3(-0.2, 0.031, 0.12)],
			"hand": Vector3(0.2, 0.9, 0.28), "blade": Vector3(0.4, 0.7, 0.4)})
	return [[0.0, ready], [4.0, crouch], [8.0, push], [11.5, long], [14.0, later], [start, struck],
			[end, struck], [end + minf(4.5, rest * 0.25), reaching],
			[end + minf(14.0, rest * 0.78), landed], [end + rest, ready]]


# Shifts the pelvis and the bent leg as one so that the knee meets the other
# trunk: up or down for a taller or shorter pair, and forward when they are far.
# Unshifted, the knee is at KNEE.
# then is where the chest will be as the knee lands, and can whether it gets him.
static func _to_chest(struck: Dictionary, before: Array, reaching: Dictionary,
		chest: Vector3, then: Vector3, can: float) -> void:
	if chest == Vector3.INF:
		return
	var on: float = clampf((2.4 - chest.x) / 0.6, 0.0, 1.0)
	var ahead: float = clampf(chest.x - 0.17 - KNEE.x, 0.0, CARRY) * on
	var extra: float = 0.0 if then == Vector3.INF else clampf(then.x - 0.17 - KNEE.x - CARRY, 0.0, FARTHER) * can
	var up: float = clampf(chest.y - KNEE.y, -0.18, 0.12) * on
	struck.hip = float(struck.hip) + up
	struck.drive = float(struck.drive) + ahead + extra
	struck.feet = [(struck.feet[0] as Vector3) + Vector3(ahead * 0.7 + extra, 0.0, 0.0),
			(struck.feet[1] as Vector3) + Vector3(ahead + extra, up, 0.0)]
	_step(before[0], extra * 0.45, 0.0)
	_step(before[1], extra * 0.7, 0.0)
	_step(before[2], ahead * 0.55 + extra * 0.7, up * 0.4)
	_step(before[3], ahead * 0.55 + extra * 0.9, up * 0.4)
	_step(reaching, ahead + extra, up * 0.6)


static func _step(pose: Dictionary, by: float, up: float) -> void:
	pose.hip = float(pose.hip) + up
	pose.drive = float(pose.drive) + by
	pose.feet = [(pose.feet[0] as Vector3) + Vector3(by, 0.0, 0.0),
			(pose.feet[1] as Vector3) + Vector3(by, 0.0, 0.0)]


## Both knees tucked high, which is the warning; then side-on, the kicking leg
## shot out heel first with the trunk leaning away from it and the other leg
## folded under; back into the tuck, and the legs reach down.
static func air_kick(ready: Dictionary, chest: Vector3, start: float, end: float,
		rest: float) -> Array:
	var tuck: Dictionary = _made(ready, {"hip": 0.85, "lean": 0.12, "kneeup": 1.0,
			"feet": [Vector3(-0.06, 0.52, -0.11), Vector3(0.08, 0.6, 0.11)],
			"hand": Vector3(0.12, 0.96, -0.36), "blade": Vector3(0.25, 0.6, -0.75)})
	var struck: Dictionary = _made(tuck, {"twist": 1.45, "lean": 0.0, "kneeup": 0.3,
			"turn1": 1.45, "hand": Vector3(-0.2, 0.86, -0.46), "blade": Vector3(-0.8, 0.0, -0.55)})
	# The heel goes toward the chest, from level with the hips to steeply down,
	# and the trunk leans away so that heel, hip and head make one line.
	var joint := Vector3(float(struck.drive), float(struck.hip), 0.0) \
			+ Basis(Vector3.UP, struck.twist) * Vector3(0.0, 0.0, 0.105)
	var pitch: float = clampf(atan2(chest.y - joint.y, maxf(chest.x - joint.x, 0.1)), -1.3, 0.0)
	struck.recline = clampf(PI / 2.0 + pitch, 0.35, 0.62)
	struck.feet = [Vector3(-0.14, 0.52, -0.04), joint + Vector3(cos(pitch), sin(pitch), 0.0) * 0.8]
	return [[0.0, ready], [3.0, tuck], [start - 3.5, tuck], [start, struck], [end, struck],
			[end + rest * 0.56, tuck], [end + rest, ready]]


static func _made(from: Dictionary, changes: Dictionary) -> Dictionary:
	var pose: Dictionary = from.duplicate()
	pose.merge(changes, true)
	return pose
