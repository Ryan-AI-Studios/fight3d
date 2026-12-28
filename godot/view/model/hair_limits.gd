# How far a swinging lock of hair may turn from where it was modelled, bone by
# bone, about the head's own axes. A head's art gives the degrees for each chain:
# {"stiffness": s, "bones": [{"in", "out", "back", "front"} for each bone]}.
# "in" is towards the nose, "out" away from the face, "back" towards the skin.
extends RefCounted


## way is a bone's direction and rest its modelled one, both of length 1 and in
## the frame the bone hangs from, however the bone lies in it. left is the
## fighter's left side, where out is +x.
static func held(way: Vector3, rest: Vector3, limit: Dictionary, left: bool) -> Vector3:
	var turn := Quaternion(rest, way)
	if turn.w < 0.0:
		turn = -turn
	if turn.get_angle() < 0.0001:
		return way
	# The turn from rest as one arrow: z is away from the face, x towards the skin.
	var by: Vector3 = turn.get_axis() * turn.get_angle()
	var out: float = 1.0 if left else -1.0
	var most: float = deg_to_rad(maxf(maxf(limit["in"], limit.out), maxf(limit.back, limit.front)))
	by.z = clampf(by.z * out, -deg_to_rad(limit["in"]), deg_to_rad(limit.out)) * out
	by.x = clampf(by.x, -deg_to_rad(limit.front), deg_to_rad(limit.back))
	# Turned about several axes at once, no further than the widest of them alone.
	by = by.limit_length(most)
	return Basis(by.normalized(), by.length()) * rest if by.length() > 0.0001 else rest
