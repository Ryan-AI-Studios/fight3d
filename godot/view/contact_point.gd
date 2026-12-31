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
	# A close strike does not strike with what its kind says. The staff's end does.
	var close: String = move.get("close", "")
	# A body with strikers of its own says where its elbow strike is: its whole
	# free arm, which the finished model leads with the elbow.
	if body.has_method("joints") \
			and (close in ["pommel", "knee"] or close == "elbow" and not body.has_method("strikers")):
		var point: Vector3 = _short(body, close)
		# The finished model's thigh is longer than the plain figure's: its knee
		# is drawn this much higher.
		var up := Vector3.UP * (0.17 if close == "knee" and body.has_method("strikers") else 0.0)
		return [[point, point + up]]
	# A body that strikes with more than a blade or a foot says so itself.
	if body.has_method("strikers"):
		return body.call("strikers", move)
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


# The point of a close strike: the left elbow, the sword's pommel or the right
# knee.
static func _short(body: Node3D, part: String) -> Vector3:
	if part == "knee":
		return body.transform * (body.call("knee", 1) as Vector3)
	var joints: Dictionary = body.call("joints")
	if part == "pommel":
		var sword: Transform3D = joints.sword
		return body.transform * (sword.origin - sword.basis.x.normalized() * 0.22)
	# The sword fighter's plain figure has no elbows: a little past its free hand.
	return body.transform * ((joints.off_hand as Vector3) + Vector3(0.18, -0.03, -0.05))


## The drawn body as [from, to, how far out counts] parts.
static func skeleton(body: Node3D) -> Array:
	var trunk: Array[Vector3] = []
	for point: Vector3 in body.call("trunk_points"):
		trunk.append(body.transform * point)
	var pelvis: Vector3 = trunk[0]
	var parts: Array = [[pelvis, trunk[1], TRUNK], [trunk[1], trunk[2], HEAD]]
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
