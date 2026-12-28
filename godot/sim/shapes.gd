# The shapes attacks reach, against upright bodies. A body exactly at the edge
# is not touched. Points are local: +x is the way the attacker faces.
extends RefCounted

const Fx := preload("res://sim/fx.gd")


## dx and dz run from the attacker's center to the target's. Horizontals sweep
## an arc of cover angle steps to each side; the rest are lanes of cover units
## to each side. from is how far in front a shape begins.
static func touches(kind: String, reach: int, cover: int, facing: int, dx: int, dz: int,
		radius: int, from: int = 0) -> bool:
	var at: Array[int] = Fx.rotate(dx, dz, -facing)
	at[0] -= from
	reach -= from
	if kind == "horizontal":
		return _arc(reach, cover, at[0], at[1], radius)
	return _lane(reach, cover, at[0], at[1], radius)


static func _lane(reach: int, half_width: int, x: int, z: int, radius: int) -> bool:
	var ahead: int = x - clampi(x, 0, reach)
	var aside: int = absi(z) - mini(absi(z), half_width)
	return ahead * ahead + aside * aside < radius * radius


static func _arc(reach: int, half_angle: int, x: int, z: int, radius: int) -> bool:
	var square: int = x * x + z * z
	if absi(Fx.angle_diff(0, Fx.angle_of(x, z))) <= half_angle:
		return square < (reach + radius) * (reach + radius)
	# Outside the angle, only the nearer straight edge can be touched.
	var edge: int = half_angle if z >= 0 else -half_angle
	var local: Array[int] = Fx.rotate(x, z, -edge)
	var ahead: int = local[0] - clampi(local[0], 0, reach)
	return ahead * ahead + local[1] * local[1] < radius * radius


## The outline of an attack's shape as local [x, z] points, for drawing.
static func outline(kind: String, reach: int, cover: int, pieces: int = 16) -> Array:
	if kind != "horizontal":
		return [[0, -cover], [reach, -cover], [reach, cover], [0, cover]]
	var points: Array = [[0, 0]]
	for i: int in pieces + 1:
		var angle: int = -cover + Fx.div_round(2 * cover * i, pieces)
		points.append(Fx.rotate(reach, 0, angle))
	return points
