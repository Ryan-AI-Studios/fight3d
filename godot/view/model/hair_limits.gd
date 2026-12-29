# How far a swinging lock of hair may turn from where it was modelled, bone by
# bone, about the head's own axes. A head's art gives the degrees for each chain:
# {"stiffness": s, "bones": [{"in", "out", "back", "front"} for each bone]}.
# "in" is towards the nose, "out" away from the face, "back" towards the skin.
extends RefCounted

## A tail's swing is the angle it has swung back from hanging straight down,
## about the head's own axes: 90 is level behind, below 0 is towards the face.
## From the first number on it is slowed, and it never reaches the second, so it
## stays behind the crown. Sideways it is free.
const BACK := Vector2(70.0, 100.0)
const FORE := Vector2(0.0, 20.0)
## Further round than this, towards the face, the nearer limit is the back one.
const OVER: float = -140.0


## way and rest as in held. soft slows it on the way to a limit; without, it is
## only kept inside, for a head that turned on since the last step. A bone
## modelled beyond a limit keeps room around its modelled place.
static func trailed(way: Vector3, rest: Vector3, soft: bool) -> Vector3:
	var swung: float = atan2(-way.z, -way.y)
	if swung < deg_to_rad(OVER):
		swung += TAU
	var was: float = atan2(-rest.z, -rest.y)
	var more: float = deg_to_rad(10.0)
	swung = _within(swung, maxf(deg_to_rad(BACK.x), was), maxf(deg_to_rad(BACK.y), was + more), soft)
	swung = -_within(-swung, maxf(deg_to_rad(FORE.x), -was),
			maxf(deg_to_rad(FORE.y), more - was), soft)
	var flat: float = Vector2(way.y, way.z).length()
	return Vector3(way.x, -cos(swung) * flat, -sin(swung) * flat)


static func _within(angle: float, from: float, end: float, soft: bool) -> float:
	if not soft:
		return minf(angle, end)
	if angle <= from:
		return angle
	return from + (end - from) * (1.0 - exp((from - angle) / (end - from)))


## way is a bone's direction and rest its modelled one, both of length 1 and in
## the frame the bone hangs from, however the bone lies in it. left is the
## fighter's left side, where out is +x.
static func held(way: Vector3, rest: Vector3, limit: Dictionary, left: bool) -> Vector3:
	var turn := Quaternion(rest, way)
	if turn.w < 0.0:
		turn = -turn
	if turn.get_angle() < 0.0001:
		return way
	# The turn from rest as one arrow, told apart about two axes across the lock:
	# one swings its end sideways, one forwards and back. The arrow lies across
	# the lock itself, so there is no turn about the lock left over to go free.
	var by: Vector3 = turn.get_axis() * turn.get_angle()
	# Turning about side takes the end to the left, wherever the lock points.
	var side: Vector3 = rest.cross(Vector3.RIGHT)
	var fore: Vector3 = side.normalized().cross(rest)
	# A lock along x has no way out there: front and back stay the head's own.
	if side.length() < 0.4:
		fore = Vector3.BACK.cross(rest).normalized()
		side = rest.cross(fore)
	side = side.normalized()
	var out: float = 1.0 if left else -1.0
	var most: float = deg_to_rad(maxf(maxf(limit["in"], limit.out), maxf(limit.back, limit.front)))
	var sideways: float = clampf(by.dot(side) * out,
			-deg_to_rad(limit["in"]), deg_to_rad(limit.out)) * out
	var forwards: float = clampf(by.dot(fore), -deg_to_rad(limit.front), deg_to_rad(limit.back))
	# Turned about both at once, no further than the widest of them alone.
	by = (side * sideways + fore * forwards).limit_length(most)
	return Basis(by.normalized(), by.length()) * rest if by.length() > 0.0001 else rest
