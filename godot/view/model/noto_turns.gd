# The turns the sword's way home is made with, none of which changes its mind
# from one tick to the next.
extends RefCounted


# Part of the way from one hold of the sword to another: the blade swings the
# short way, and the edge always rolls the same way round, so that it never
# changes its mind near half a turn.
static func swung(from: Transform3D, to: Transform3D, part: float) -> Transform3D:
	var swing := Quaternion(from.basis.z, to.basis.z)
	var roll: float = (swing * from.basis.y).signed_angle_to(to.basis.y, to.basis.z)
	var now: Basis = Basis(Quaternion.IDENTITY.slerp(swing, part)) * from.basis
	now = Basis(now.z, wrapf(roll, -PI * 1.5, PI * 0.5) * part) * now
	return Transform3D(now.orthonormalized(), from.origin.lerp(to.origin, part))


# Part of the way between two turns of a hand, always the same way round: near
# half a turn the short way changes from one tick to the next.
static func partly(from: Quaternion, to: Quaternion, part: float) -> Quaternion:
	var by: Quaternion = from.inverse() * to
	if by.w < 0.0:
		by = -by
	var angle: float = by.get_angle()
	if absf(angle) < 0.001:
		return to
	var axis: Vector3 = by.get_axis().normalized()
	if axis.y > 0.0:
		axis = -axis
		angle = -angle
	return from * Quaternion(axis, wrapf(angle, -PI * 0.5, PI * 1.5) * part)


# An angle held to the limit, easing back to nothing toward half a turn, so that
# it never flips from one limit to the other.
static func within(angle: float, limit: float) -> float:
	if absf(angle) <= limit:
		return angle
	return signf(angle) * limit * (PI - absf(angle)) / (PI - limit)


static func square(vector: Vector3, to: Vector3) -> Vector3:
	return (vector - to * vector.dot(to)).normalized()
