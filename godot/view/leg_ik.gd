# Bends a two-part leg so that the ankle reaches a point, the knee going toward
# pole. Everything is in the space of the leg's parent.
extends RefCounted


## Turns the thigh and shin joints. Both parts hang along their own -y.
static func solve(thigh: Node3D, shin: Node3D, target: Vector3, pole: Vector3) -> void:
	var upper: float = -shin.position.y
	var lower: float = -(shin.get_child(shin.get_child_count() - 1) as Node3D).position.y
	var to: Vector3 = target - thigh.position
	var span: float = clampf(to.length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var along: Vector3 = to.normalized() if to.length() > 0.001 else Vector3.DOWN
	var bend: Vector3 = pole - along * pole.dot(along)
	if bend.length() < 0.001:
		bend = Vector3.BACK - along * Vector3.BACK.dot(along)
	bend = bend.normalized()
	var angle: float = acos(clampf((upper * upper + span * span - lower * lower)
			/ (2.0 * upper * span), -1.0, 1.0))
	var knee: Vector3 = along * cos(angle) * upper + bend * sin(angle) * upper
	# The knee's hinge, the same for both bones and however far the leg folds.
	var hinge: Vector3 = along.cross(bend)
	thigh.basis = _down(knee, hinge)
	shin.basis = thigh.basis.inverse() * _down(along * span - knee, hinge)


# A basis whose -y points along a direction, at right angles to the hinge, and
# whose z is the hinge: x leans the way the knee bends.
static func _down(direction: Vector3, hinge: Vector3) -> Basis:
	var y: Vector3 = -direction.normalized()
	return Basis(y.cross(hinge), y, hinge)
