# Where a guarded blow is stopped: on the guarding weapon, at its closest to the
# striker's, so that the flash never sits on the face or chest behind it.
extends RefCounted

## Meters from the weapon toward the striker, for a blow by a weapon. A foot's
## flash sits on the weapon itself: any nearer the striker reads as on his body.
const OUT: float = 0.08


## Moves a guarded blow's event there and returns it; any other comes back as it
## was. blades holds each fighter's inner and outer marker, and without the
## guard's the contact stays put. "guarded" is 1 by a weapon, 2 by a foot: a
## foot's is on the guard at the height of the toes.
static func place(event: Dictionary, blades: Array, feet: Array) -> Dictionary:
	var by: int = int(event.get("guarded", 0))
	if by == 0:
		return event
	var guard: Array = _ends(blades, 1 - int(event.who))
	if guard.is_empty():
		return event
	var back: Vector3 = -Vector3(event.direction.x, 0.0, event.direction.z).normalized()
	var strike: Array = _ends(blades, int(event.who))
	var foot: Array = _ends(feet, int(event.who))
	var on: Vector3
	if by == 2 and not foot.is_empty():
		on = at_height(guard[0], guard[1], (foot[1] as Vector3).y)
	elif by == 2 or strike.is_empty():
		on = Geometry3D.get_closest_point_to_segment(event.position + back * 0.3, guard[0], guard[1])
	else:
		on = Geometry3D.get_closest_points_between_segments(guard[0], guard[1], strike[0], strike[1])[0]
	event.position = on if by == 2 else on + back * OUT
	return event


## The spot of the segment at this height, or its end nearest to it.
static func at_height(from: Vector3, to: Vector3, height: float) -> Vector3:
	if is_equal_approx(from.y, to.y):
		return (from + to) * 0.5
	return from.lerp(to, clampf((height - from.y) / (to.y - from.y), 0.0, 1.0))


static func _ends(blades: Array, who: int) -> Array:
	if blades.size() <= who or (blades[who] as Array).size() != 2 or not (blades[who] as Array).all(
			func(marker: Variant) -> bool: return is_instance_valid(marker) and (marker as Node3D).is_inside_tree()):
		return []
	return [(blades[who][0] as Node3D).global_position, (blades[who][1] as Node3D).global_position]
