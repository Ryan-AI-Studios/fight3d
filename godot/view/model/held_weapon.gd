# Where the retarget has the fighter's weapon, as one place and turn: the staff,
# or the sword from its hand. For the drawings laid over the posed model.
extends RefCounted


static func of(retarget: RefCounted) -> Transform3D:
	if retarget.has_method("grow"):
		return retarget.staff
	var along: Vector3 = (retarget.point - retarget.grip).normalized()
	var edge: Vector3 = retarget.blade_edge
	edge = (edge - along * edge.dot(along)).normalized()
	return Transform3D(Basis(edge.cross(along), edge, along), retarget.grip)


static func carry(retarget: RefCounted, weapon: Transform3D) -> void:
	if retarget.has_method("grow"):
		retarget.staff = weapon
		return
	var long: float = retarget.grip.distance_to(retarget.point)
	retarget.grip = weapon.origin
	retarget.point = weapon.origin + weapon.basis.z * long
	retarget.blade_edge = weapon.basis.y
