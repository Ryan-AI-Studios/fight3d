# Where a blow shows: the spot on the drawn blade or foot nearest the height the
# move names, as long as that is on the body being hit. Read from the posed
# stand-ins, so it is only right once they have been drawn.
extends RefCounted

## How far out from the middle of a limb or trunk still counts as on the body:
## the drawn thickness and about five centimeters.
const LEGS: float = 0.13
const TRUNK: float = 0.2
const HEAD: float = 0.18
const SAMPLES: int = 40


## The part that strikes, as pairs of points in the match view's space.
static func weapon(body: Node3D, move: Dictionary) -> Array:
	if move.kind != "kick":
		var blade: Node3D = body.call("blade")
		return [[_out(body, blade, Vector3(-0.5, 0.0, 0.0)), _out(body, blade, Vector3(0.5, 0.0, 0.0))]]
	var foot: Node3D = body.call("kicking_foot")
	var toe: Vector3 = _out(body, foot, Vector3(0.16, 0.0, 0.0))
	var ankle: Vector3 = _out(body, foot, Vector3.ZERO)
	var parts: Array = [[ankle, toe]]
	# A knee strikes with the knee, not with the foot drawn in under it.
	if move.direction == "up":
		parts.append([body.transform * (body.call("knee", 1) as Vector3), ankle])
	return parts


## The drawn body as [from, to, how far out counts] parts.
static func skeleton(body: Node3D) -> Array:
	var foot: Node3D = body.call("kicking_foot")
	var hips: Node3D = foot.get_parent().get_parent().get_parent()
	var spine: Node3D = hips.get_child(0)
	var height: float = body.get("_height")
	var pelvis: Vector3 = _out(body, hips, Vector3.ZERO)
	var chest: Vector3 = _out(body, spine, Vector3(0.0, height * 0.33, 0.0))
	var head: Vector3 = _out(body, spine, Vector3(0.0, height * 0.455, 0.0))
	var parts: Array = [[pelvis, chest, TRUNK], [chest, head, HEAD]]
	for i: int in 2:
		var knee: Vector3 = body.transform * (body.call("knee", i) as Vector3)
		var ankle: Vector3 = body.transform * (body.call("ankle", i) as Vector3)
		parts.append([pelvis, knee, LEGS])
		parts.append([knee, ankle, LEGS])
	return parts


## aim is where the move's height says the blow lands. The answer is on the body:
## on the weapon if the weapon is there, otherwise the nearest the body comes.
static func place(aim: Vector3, striking: Array, target: Array) -> Vector3:
	var best: Vector3 = aim
	var best_score: float = INF
	for part: Array in striking:
		for i: int in SAMPLES + 1:
			var point: Vector3 = (part[0] as Vector3).lerp(part[1], float(i) / SAMPLES)
			var off: float = maxf(outside(point, target), 0.0)
			# Being on the body counts far more than being at the height.
			var score: float = off * 100.0 + point.distance_to(aim)
			if score < best_score:
				best_score = score
				best = point
	return _onto(best, target)


## How far a point is from the body, zero or less when it is on it.
static func outside(point: Vector3, target: Array) -> float:
	var least: float = INF
	for part: Array in target:
		least = minf(least, point.distance_to(
				Geometry3D.get_closest_point_to_segment(point, part[0], part[1])) - float(part[2]))
	return least


## The least distance between a point and the weapon.
static func apart(point: Vector3, striking: Array) -> float:
	var least: float = INF
	for part: Array in striking:
		least = minf(least, point.distance_to(
				Geometry3D.get_closest_point_to_segment(point, part[0], part[1])))
	return least


# Brings a point that is off the body to its surface.
static func _onto(point: Vector3, target: Array) -> Vector3:
	var off: float = outside(point, target)
	if off <= 0.0:
		return point
	var nearest: Vector3 = point
	var least: float = INF
	for part: Array in target:
		var on: Vector3 = Geometry3D.get_closest_point_to_segment(point, part[0], part[1])
		var away: float = point.distance_to(on) - float(part[2])
		if away < least:
			least = away
			nearest = on + (point - on).limit_length(part[2])
	return nearest


static func _out(body: Node3D, node: Node3D, local: Vector3) -> Vector3:
	var point: Vector3 = local
	var at: Node3D = node
	while at != body:
		point = at.transform * point
		at = at.get_parent()
	return body.transform * point
