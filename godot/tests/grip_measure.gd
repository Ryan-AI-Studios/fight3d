# How Shihou's finished model holds its staff as it is drawn now: for the grip's
# suite and for the sheets. Not a suite. Lengths in meters, angles in degrees.
extends RefCounted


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
