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
	thigh.basis = _down(knee, bend)
	shin.basis = thigh.basis.inverse() * _down(along * span - knee, bend)


# A basis whose -y points along a direction and whose x leans toward front.
static func _down(direction: Vector3, front: Vector3) -> Basis:
	var y: Vector3 = -direction.normalized()
	var x: Vector3 = front - y * front.dot(y)
	if x.length() < 0.001:
		x = Vector3.RIGHT - y * y.x
	x = x.normalized()
	return Basis(x, y, x.cross(y))
