# How far a swinging lock of hair may turn from where it was modelled, bone by
# bone, about the head's own axes. A head's art gives the degrees for each chain:
# {"stiffness": s, "bones": [{"in", "out", "back", "front"} for each bone]}.
# "in" is towards the nose, "out" away from the face, "back" towards the skin.
extends RefCounted


## way is a bone's direction and rest its modelled one, both in the frame the bone
## hangs from. left is the fighter's left side, where out is +x.
static func held(way: Vector3, rest: Vector3, limit: Dictionary, left: bool) -> Vector3:
	var out: float = 1.0 if left else -1.0
	# Angles from straight down: to the side away from the face, and forward.
	var side: float = angle_difference(atan2(rest.x * out, -rest.y), atan2(way.x * out, -way.y))
	var front: float = angle_difference(atan2(rest.z, -rest.y), atan2(way.z, -way.y))
	side = clampf(side, -deg_to_rad(limit["in"]), deg_to_rad(limit.out))
	front = clampf(front, -deg_to_rad(limit.back), deg_to_rad(limit.front))
	# Both at once turn no further than the widest of them alone.
	var most: float = deg_to_rad(maxf(maxf(limit["in"], limit.out), maxf(limit.back, limit.front)))
	var far: float = Vector2(side, front).length()
	if far > most and far > 0.0:
		side *= most / far
		front *= most / far
	side += atan2(rest.x * out, -rest.y)
	front += atan2(rest.z, -rest.y)
	return Vector3(tan(side) * out, -1.0, tan(front)).normalized()
