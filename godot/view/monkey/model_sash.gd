# The part of the sash's long end that reaches the floor lies on it in front of
# him, flat and face up: swinging bones bend, but do not roll cloth over. Run it
# after the live cloth. For looks only, and nothing is fed back to the cloth.
extends RefCounted

## Height of the bones over the floor; the cloth hangs up to 1 cm lower.
const LIFT: float = 0.014
## How far past the last bone the cloth goes.
const END: float = 0.13


## floor_y is the floor's height in the skeleton's own space. It lays the cloth
## out only near the floor and while the hips are upright: in a roll or on his back
## "in front of him" has no meaning, and the cloth would whip round. There it is
## only kept from going under the floor.
static func lay(skeleton: Skeleton3D, floor_y: float) -> void:
	var first: int = skeleton.find_bone("SashEnd1")
	if first < 0:
		return
	var hips: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone("Hips"))
	var ahead: Vector3 = hips.basis.z
	ahead = Vector3(ahead.x, 0.0, ahead.z).normalized()
	var upright: float = smoothstep(0.35, 0.65, hips.basis.y.normalized().y)
	var above: Transform3D = skeleton.get_bone_global_pose(skeleton.get_bone_parent(first))
	var low: float = floor_y + LIFT
	var rest := Vector3.DOWN
	for i: int in range(1, 5):
		var bone: int = skeleton.find_bone("SashEnd%d" % i)
		var at: Transform3D = above * skeleton.get_bone_pose(bone)
		var turned: Basis = at.basis.orthonormalized()
		if i < 4:
			rest = skeleton.get_bone_rest(skeleton.find_bone("SashEnd%d" % (i + 1))).origin
		var length: float = rest.length() if i < 4 else END
		var way: Vector3 = (turned * rest).normalized()
		var near: float = (1.0 - smoothstep(0.0, 0.05, at.origin.y + way.y * length - low)) * upright
		if near > 0.0:
			var drop: float = clampf((low - at.origin.y) / length, -1.0, 1.0)
			var flat: Vector3 = ahead * sqrt(1.0 - drop * drop) + Vector3(0.0, drop, 0.0)
			# Turned part way, not blended: opposite directions would blend to nothing.
			var next: Vector3 = Quaternion.IDENTITY.slerp(Quaternion(way, flat), near) * way
			turned = Basis(Quaternion(way, next)) * turned
			way = next
		# Still under the floor: up to it, the way it already points.
		var least: float = clampf((low - at.origin.y) / length, -1.0, 1.0)
		if way.y < least:
			var along: Vector3 = (Vector3(way.x, 0.0, way.z) + ahead * 0.05).normalized()
			# Hanging straight down from a man flat on his back: any level way.
			if along == Vector3.ZERO:
				along = Vector3.FORWARD
			var above_floor: Vector3 = (along * sqrt(1.0 - least * least) + Vector3.UP * least).normalized()
			turned = Basis(Quaternion(way, above_floor)) * turned
			way = above_floor
		var roll: float = upright * smoothstep(0.25, 0.75, Vector2(way.x, way.z).length()) \
				* (1.0 - smoothstep(0.04, 0.1, at.origin.y + way.y * length - floor_y))
		var up: Vector3 = Vector3.UP - way * way.y
		if roll > 0.0 and up.length() > 0.01:
			var face: Vector3 = (turned.z - way * turned.z.dot(way)).normalized()
			turned = Basis(way, face.signed_angle_to(up.normalized(), way) * roll) * turned
		skeleton.set_bone_pose_rotation(bone,
				(above.basis.orthonormalized().inverse() * turned).get_rotation_quaternion())
		above = Transform3D(turned, at.origin)
