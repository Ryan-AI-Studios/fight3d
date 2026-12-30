# Where the bones, the bodies and the weapons of a throw are, for throw_suite.gd.
extends RefCounted

const HeldWeapon := preload("res://view/model/held_weapon.gd")

const TRUNK: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]
## [from, to, how thick] of a body's parts.
const BODY: Array = [["Hips", "Chest", 0.12], ["Chest", "Neck", 0.12], ["Neck", "Head", 0.08],
		["LeftUpperLeg", "LeftLowerLeg", 0.07], ["RightUpperLeg", "RightLowerLeg", 0.07],
		["LeftLowerLeg", "LeftFoot", 0.045], ["RightLowerLeg", "RightFoot", 0.045]]


static func at(game: Node, i: int, bone: String) -> Vector3:
	var skeleton: Skeleton3D = game.view.model(i).get("skeleton")
	return skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)


static func bones(game: Node) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in 2:
		for bone: String in TRUNK:
			out.append(at(game, i, bone))
		for side: String in ["Left", "Right"]:
			for bone: String in ["LowerArm", "Hand", "LowerLeg", "Foot"]:
				out.append(at(game, i, side + bone))
	return out


static func far(a: Array[Vector3], b: Array[Vector3]) -> float:
	var most: float = 0.0
	for i: int in a.size():
		most = maxf(most, a[i].distance_to(b[i]))
	return most


static func bend(game: Node, i: int, a: String, b: String, c: String) -> float:
	return rad_to_deg((at(game, i, b) - at(game, i, a)).angle_to(at(game, i, c) - at(game, i, b)))


# How near fighter 0's blade comes to either one's shins.
static func shins(game: Node) -> float:
	var model: Node3D = game.view.model(0)
	var sword: RefCounted = model.get("retarget")
	var near: float = INF
	for i: int in 2:
		for side: String in ["Left", "Right"]:
			var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
					model.to_global(sword.grip), model.to_global(sword.point),
					at(game, i, side + "LowerLeg"), at(game, i, side + "Foot"))
			near = minf(near, closest[0].distance_to(closest[1]) - 0.045)
	return near


# The thrower's left hand from the upper arm it pulls.
static func pull(game: Node) -> float:
	var arm: Vector3 = at(game, 1, "RightUpperArm").lerp(at(game, 1, "RightLowerArm"), 0.4)
	return at(game, 0, "LeftHand").distance_to(arm)


static func turned(game: Node, i: int, left: String, right: String) -> float:
	var line: Vector3 = at(game, i, right) - at(game, i, left)
	return rad_to_deg(Vector2(0.0, 1.0).angle_to(Vector2(line.x, line.z)))


# How far apart the two bodies' trunks and legs are at the nearest; under 0 is into.
static func gap(game: Node) -> float:
	var gap: float = INF
	for one: Array in BODY:
		for two: Array in BODY:
			var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
					at(game, 0, one[0]), at(game, 0, one[1]),
					at(game, 1, two[0]), at(game, 1, two[1]))
			gap = minf(gap, near[0].distance_to(near[1]) - float(one[2]) - float(two[2]))
	return gap


# How near fighter i's weapon comes to the other's trunk and head.
static func weapon(game: Node, i: int) -> float:
	var model: Node3D = game.view.model(i)
	var retarget: RefCounted = model.get("retarget")
	var held: Transform3D = HeldWeapon.of(retarget)
	var ends: Array = [held.origin - held.basis.y * 0.8, held.origin + held.basis.y * 0.8] \
			if retarget.has_method("grow") else [retarget.grip, retarget.point]
	var near: float = INF
	for part: Array in BODY.slice(0, 3):
		var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
				model.to_global(ends[0]), model.to_global(ends[1]),
				at(game, 1 - i, part[0]), at(game, 1 - i, part[1]))
		near = minf(near, closest[0].distance_to(closest[1]) - float(part[2]))
	return near
