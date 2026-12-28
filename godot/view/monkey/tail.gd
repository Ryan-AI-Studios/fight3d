# Where a tail runs, from three numbers that say nothing of its length, so that
# a body with more joints reads the same pose. shape is how far it rises from
# straight back, how far it swings toward the fighter's right and how much
# further it curls upward along its length, all in radians. It never goes under
# the floor.
extends RefCounted


## The points from the root to the end. hips places the root, floor_at is the
## floor's height and thick how far the tail's middle stays above it.
static func points(root: Vector3, hips: Basis, shape: Vector3, length: float, parts: int,
		floor_at: float, thick: float) -> Array[Vector3]:
	# A body rolling over brings the root down to the floor too.
	var at := Vector3(root.x, maxf(root.y, floor_at + thick), root.z)
	var result: Array[Vector3] = [at]
	var step: float = length / float(parts)
	for i: int in parts:
		var along: float = float(i + 1) / float(parts)
		var rise: float = shape.x + shape.z * along
		var round_to: float = shape.y * along
		var way: Vector3 = hips * Vector3(-cos(rise) * cos(round_to), sin(rise),
				cos(rise) * sin(round_to))
		way = way.normalized()
		var next: Vector3 = at + way * step
		if next.y < floor_at + thick:
			# Lifted as far as it takes, and along the floor from there.
			var up: float = clampf((floor_at + thick - at.y) / step, -1.0, 1.0)
			var flat := Vector2(way.x, way.z)
			flat = flat.normalized() if flat.length() > 0.001 else Vector2.LEFT
			flat *= sqrt(1.0 - up * up)
			next = at + Vector3(flat.x, up, flat.y) * step
		at = next
		result.append(at)
	return result
