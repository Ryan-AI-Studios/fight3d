# Where the large shapes of a heavy blow go: behind the one struck.
extends RefCounted

const Spec := preload("res://view/effects/spec.gd")


## The shader value that sets a shape past the struck body, however the camera
## is turned, so that nothing need open over it. forward is the camera's.
static func set_back(s: Spec, forward: Vector3) -> Dictionary:
	return {"lift": -(maxf((body(s) - s.at).dot(forward), 0.0) + 0.5)}


## The struck body, at the height of the contact.
static func body(s: Spec) -> Vector3:
	if s.target != Vector3.INF:
		return Vector3(s.target.x, s.at.y, s.target.z)
	return s.at + Vector3(s.direction.x, 0.0, s.direction.z).normalized() * 0.32


## The screen angle that goes on past the one struck, a little upward. right is
## screen right in the world.
static func past(s: Spec, right: Vector3) -> float:
	return 0.15 if Vector3(s.direction.x, 0.0, s.direction.z).dot(right) >= 0.0 else PI - 0.15
