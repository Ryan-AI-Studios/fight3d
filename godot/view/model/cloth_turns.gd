# The directions a swinging piece may take, at the edges of what a turn can do.
extends RefCounted


## A hanging piece's direction, lowered to the least it must drop. One that
## points straight up has no side of its own to fall to.
static func drooped(out: Vector3, least: float) -> Vector3:
	if out.y <= -least:
		return out
	var flat := Vector2(out.x, out.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector2.RIGHT
	flat *= sqrt(1.0 - least * least)
	return Vector3(flat.x, -least, flat.y)


## The turn from one direction to another, also between exactly opposite ones.
static func swing(from: Vector3, to: Vector3) -> Basis:
	if from.dot(to) > -0.999:
		return Basis(Quaternion(from, to))
	var aside: Vector3 = Vector3.RIGHT if absf(from.x) < 0.9 else Vector3.UP
	return Basis(aside.cross(from).normalized(), PI)
