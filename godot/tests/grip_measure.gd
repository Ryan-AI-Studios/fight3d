# How Shihou's finished model holds its staff as it is drawn now: for the grip's
# suite and for the sheets. Not a suite. Lengths in meters, angles in degrees.
extends RefCounted

const BodyShape := preload("res://view/model/body_shape.gd")


static func _at(model: Node3D, bone: String) -> Vector3:
	return model.retarget.rig.at(bone)


## Per hand, front one first: how far the palm is off the staff's middle line,
## the wrist's bend, the elbow's angle (180 is straight), how far the hand is
## behind the chest's plane, and whether the palm is under the shoulders.
static func hands(model: Node3D) -> Array:
	var staff: Transform3D = model.retarget.staff
	var way: Vector3 = staff.basis.y.normalized()
	var left: Vector3 = _at(model, "LeftUpperArm")
	var right: Vector3 = _at(model, "RightUpperArm")
	var mid: Vector3 = (left + right) * 0.5
	var hips: Vector3 = _at(model, "Hips")
	var neck: Vector3 = _at(model, "Neck")
	var chest: Vector3 = hips.lerp(neck, 0.6)
	var forward: Vector3 = (neck - hips).cross(right - left).normalized()
	var out: Array = []
	for side: String in ["Left", "Right"]:
		var hand: Vector3 = _at(model, side + "Hand")
		var knuckle: Vector3 = _at(model, side + "MiddleProximal")
		var elbow: Vector3 = _at(model, side + "LowerArm")
		var palm: Vector3 = hand.lerp(knuckle, 0.75)
		var from: Vector3 = palm - staff.origin
		out.append({"off": (from - way * from.dot(way)).length(),
				"wrist": rad_to_deg((hand - elbow).angle_to(knuckle - hand)),
				"elbow": rad_to_deg((hand - elbow).angle_to(_at(model, side + "UpperArm") - elbow)),
				"behind": -(hand - chest).dot(forward),
				"low": palm.y < mid.y,
				"turn": (model.retarget.rig.turned(side + "Hand") as Basis).get_rotation_quaternion()})
	return out


## The staff's line to the head, the neck and the middle of the chest.
static func clear(model: Node3D) -> Array:
	var staff: Transform3D = model.retarget.staff
	var front: Vector3 = model.retarget.point
	var back: Vector3 = staff.origin * 2.0 - front
	var out: Array = []
	for at: Vector3 in [_at(model, "Head") + Vector3.UP * 0.09, _at(model, "Neck"),
			_at(model, "UpperChest")]:
		out.append(Geometry3D.get_closest_point_to_segment(at, back, front).distance_to(at))
	return out


## The staff's half thickness.
const THICK: float = 0.018
## Half a thigh's.
const THIGH: float = 0.07


## How deep the staff is in the trunk and hips, and in the thighs; 0 is clear.
## slices is BodyShape.trunk_of the model, measured once.
static func inside(model: Node3D, slices: Array) -> Array:
	var rig: RefCounted = model.retarget.rig
	var front: Vector3 = model.retarget.point
	var back: Vector3 = (model.retarget.staff as Transform3D).origin * 2.0 - front
	var trunk: float = 0.0
	var thighs: float = 0.0
	var bones: Array = []
	for bone: String in BodyShape.BONES:
		bones.append([rig.rest(bone), rig.at(bone), (rig.turned(bone) as Basis).inverse()])
	for i: int in 121:
		var at: Vector3 = back.lerp(front, i / 120.0)
		for slice: Array in slices:
			# A slice goes with the highest trunk bone under it.
			var owner: Array = bones[0]
			for bone: Array in bones:
				if (bone[0] as Vector3).y <= slice[0]:
					owner = bone
			var p: Vector3 = (owner[0] as Vector3) + (owner[2] as Basis) * (at - (owner[1] as Vector3))
			if p.y < slice[0] or p.y >= float(slice[0]) + BodyShape.SLICE:
				continue
			var deep: float = float(slice[2]) + THICK
			var wide: float = float(slice[3]) + THICK
			var out: float = Vector2((p.x - float(slice[1])) / deep, p.z / wide).length()
			trunk = maxf(trunk, (1.0 - out) * minf(deep, wide))
		for side: String in ["Left", "Right"]:
			var near: Vector3 = Geometry3D.get_closest_point_to_segment(at, rig.at(side + "UpperLeg"),
					rig.at(side + "LowerLeg"))
			thighs = maxf(thighs, THIGH + THICK - near.distance_to(at))
	return [trunk, thighs]


## How near the staff and the forearms come to the middle of his head as seen
## from either side of him.
static func face(model: Node3D) -> float:
	var head: Vector3 = _at(model, "Head") + Vector3.UP * 0.09
	var front: Vector3 = model.retarget.point
	var back: Vector3 = (model.retarget.staff as Transform3D).origin * 2.0 - front
	var lines: Array = [[back, front]]
	for side: String in ["Left", "Right"]:
		lines.append([_at(model, side + "LowerArm"), _at(model, side + "Hand")])
	var near: float = INF
	var flat := Vector3(1.0, 1.0, 0.0)
	for line: Array in lines:
		near = minf(near, Geometry3D.get_closest_point_to_segment(head * flat,
				(line[0] as Vector3) * flat, (line[1] as Vector3) * flat).distance_to(head * flat))
	return near


## The way each hand's fist closes round a shaft, in the hand's own space, front
## one first: taken from a picture of him at the ready, both hands closed on it.
static func fists(model: Node3D) -> Array:
	var staff: Transform3D = model.retarget.staff
	var way: Vector3 = staff.basis.y.normalized()
	var rig: RefCounted = model.retarget.rig
	return ["Left", "Right"].map(func(side: String) -> Vector3:
		return (rig.turned(side + "Hand") as Basis).inverse() * way)


## Per hand, how far its fist's way is from the staff's, in degrees, up to 180:
## a fist turned end for end along the staff reads as that.
static func twisted(model: Node3D, closed: Array) -> Array:
	var way: Vector3 = (model.retarget.staff as Transform3D).basis.y.normalized()
	var rig: RefCounted = model.retarget.rig
	var out: Array = []
	for i: int in 2:
		var now: Vector3 = (rig.turned(["Left", "Right"][i] + "Hand") as Basis) * (closed[i] as Vector3)
		out.append(rad_to_deg(acos(clampf(now.normalized().dot(way), -1.0, 1.0))))
	return out


## The seats that lose his near arm behind his trunk: 1 sees his right side, 2
## his left. In the stand-in's space, +z his right.
static func hidden(model: Node3D) -> Array:
	var rig: RefCounted = model.retarget.rig
	var low: Vector3 = rig.at("Hips")
	var high: Vector3 = rig.at("Neck")
	var out: Array = []
	for seat: int in 2:
		var side: String = ["Right", "Left"][seat]
		var toward: float = [1.0, -1.0][seat]
		var lost: bool = true
		for point: Vector3 in [rig.at(side + "Hand"), rig.at(side + "Hand").lerp(rig.at(side + "LowerArm"), 0.5)]:
			var on := Geometry2D.get_closest_point_to_segment(Vector2(point.x, point.y),
					Vector2(low.x, low.y), Vector2(high.x, high.y))
			var far: float = Vector2(point.x, point.y).distance_to(on)
			var share: float = Vector2(low.x, low.y).distance_to(on) / Vector2(low.x, low.y).distance_to(Vector2(high.x, high.y))
			if far > 0.15 or (point.z - low.lerp(high, share).z) * toward > 0.08:
				lost = false
		out.append(int(lost))
	return out


## The rear elbow above its own shoulder, in meters, counted while the rear hand
## is below the chest, and how far the upper arm is rolled about its own length
## from rest, on the chest, in degrees.
static func shoulder(model: Node3D) -> Array:
	var rig: RefCounted = model.retarget.rig
	var up: float = rig.at("RightLowerArm").y - rig.at("RightUpperArm").y
	if rig.at("RightHand").y >= rig.at("Hips").lerp(rig.at("Neck"), 0.6).y:
		up = 0.0
	var along: Vector3 = (rig.rest("RightLowerArm") - rig.rest("RightUpperArm")).normalized()
	var own: Quaternion = ((rig.turned("UpperChest") as Basis).inverse()
			* (rig.turned("RightUpperArm") as Basis)).get_rotation_quaternion()
	var roll: float = 2.0 * atan2(Vector3(own.x, own.y, own.z).dot(along), own.w)
	return [up, rad_to_deg(wrapf(roll, -PI, PI))]
