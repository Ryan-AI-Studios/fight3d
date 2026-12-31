# The directions a swinging piece may take, at the edges of what a turn can do.
extends RefCounted

## How far behind the elbow a tucked strip stays, in meters.
const TUCK: float = 0.05
## The front hem stays this far under the knee, and the cloth above it may rise
## this far over it.
const HEM_UNDER: float = 0.05
const BILLOW: float = 0.12
## The back hem stays this far off the floor and behind the knee's line.
const HEM_CLEAR: float = 0.08
const CALF: float = 0.04

const HairLimits := preload("res://view/model/hair_limits.gd")

## A trouser's third bone turns with the shin up to this far.
const KNEE_FOLLOW: float = 1.396
## A knee this little under its hip is raised, and a thigh this thick is covered.
## The cloth starts to ride up as the knee leaves the lower depth.
const RAISED: float = 0.2
const RISING: float = 0.4
const THIGH: float = 0.09


# The turn a trouser's lower bones take from the knee.
static func fold(skeleton: Skeleton3D, knee: int) -> Basis:
	var turn: Quaternion = skeleton.get_bone_pose_rotation(knee).normalized()
	var angle: float = turn.get_angle()
	if angle > PI:
		angle = TAU - angle
	return Basis(Quaternion.IDENTITY.slerp(turn, minf(1.0, KNEE_FOLLOW / maxf(angle, 0.001))))


## A hanging piece's direction, lowered to the least it must drop. One that
## points straight up has no side of its own to fall to.
static func drooped(out: Vector3, least: float) -> Vector3:
	if out.y <= -least:
		return out
	var flat := Vector2(out.x, out.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector2.RIGHT
	flat *= sqrt(1.0 - least * least)
	return Vector3(flat.x, -least, flat.y)


## The turn from one direction to another, also between exactly opposite ones.
static func swing(from: Vector3, to: Vector3) -> Basis:
	if from.dot(to) > -0.999:
		return Basis(Quaternion(from, to))
	var aside: Vector3 = Vector3.RIGHT if absf(from.x) < 0.9 else Vector3.UP
	return Basis(aside.cross(from).normalized(), PI)


## What the bones below hang from, once this one has turned from seg to way. One
## with no length turns nothing.
static func carried(frame: Basis, seg: Vector3, way: Vector3) -> Basis:
	var from: Vector3 = (frame * seg).normalized()
	var to: Vector3 = way.normalized()
	if from.is_normalized() and to.is_normalized():
		return swing(from, to) * frame
	return frame


## A posed bone's way, held once more if it is free of the floor, for a head that
## turned since the last step. from is its posed joint: its end stays off the floor.
static func again(frame: Basis, head: Basis, seg: Vector3, way: Vector3, limit: Dictionary,
		left: bool, tail: bool, free: bool, from: Vector3, floor_y: float,
		length: float) -> Vector3:
	if not free:
		limit = {}
		tail = false
	if not limit.is_empty():
		way = held(frame, seg, way, limit, left)
	if tail:
		way = trailed(head, seg, way, false)
	var end: Vector3 = from + way.normalized() * length
	return (at_height(from, end, length, floor_y) - from).normalized() if end.y < floor_y else way


## Where a piece of hair with limits ends up: held within them, a tail behind its
## head, and only then kept off the floor, at the length it has. frame is what a
## lock's bone hangs from; limit is {} where it has none.
static func bounded(head: Basis, frame: Basis, seg: Vector3, from: Vector3, next: Vector3,
		limit: Dictionary, left: bool, tail: bool, floor_y: float, length: float) -> Vector3:
	var way: Vector3 = next - from
	if not limit.is_empty():
		way = held(frame, seg, way, limit, left)
	if tail:
		way = trailed(head, seg, way, true)
	var out: Vector3 = from + way.normalized() * length
	return at_height(from, out, length, floor_y) if out.y < floor_y else out


## A lock's direction in the world, held to its limits about the frame it hangs
## from. seg is the modelled bone in that frame.
static func held(frame: Basis, seg: Vector3, way: Vector3, limit: Dictionary, left: bool) -> Vector3:
	return frame * HairLimits.held((frame.inverse() * way).normalized(), seg.normalized(), limit, left)


## A tail's direction in the world, held behind the head that frame turns with.
static func trailed(frame: Basis, seg: Vector3, way: Vector3, soft: bool) -> Vector3:
	return frame * HairLimits.trailed((frame.inverse() * way).normalized(), seg.normalized(), soft)


## next moved to a height, as far as a cloth of this length from from can reach.
static func at_height(from: Vector3, next: Vector3, length: float, height: float) -> Vector3:
	var drop: float = clampf((height - from.y) / length, -1.0, 1.0)
	var flat := Vector2(next.x - from.x, next.z - from.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector2.RIGHT
	flat *= sqrt(1.0 - drop * drop)
	return from + Vector3(flat.x, drop, flat.y) * length


# A point brought back to behind the second arm's elbow.
static func behind(skeleton: Skeleton3D, to_world: Transform3D, point: Vector3) -> Vector3:
	var elbow: Vector3 = to_world * skeleton.get_bone_global_pose(skeleton.find_bone("LeftLowerArm")).origin
	var back: Vector3 = -(to_world.basis * skeleton.get_bone_global_pose(
			skeleton.find_bone("UpperChest")).basis.z).normalized()
	return point + back * maxf(TUCK - (point - elbow).dot(back), 0.0)


# A point under a raised thigh brought round to its upper side.
static func over(skeleton: Skeleton3D, joint: int, to_world: Transform3D, from: Vector3,
		next: Vector3, length: float) -> Vector3:
	var knee: Vector3 = to_world * skeleton.get_bone_global_pose(joint).origin
	var hip: Vector3 = to_world * skeleton.get_bone_global_pose(skeleton.get_bone_parent(joint)).origin
	# The other leg stands: its knee is far under its hip. Taken up all at once,
	# the panel would crumple at the hip.
	var lifted: float = 1.0 - smoothstep(RAISED, RISING, hip.y - knee.y)
	if lifted <= 0.0:
		return next
	var axis: Vector3 = (knee - hip).normalized()
	var up: Vector3 = (Vector3.UP - axis * axis.y).normalized()
	# How far along the thigh; past the knee the cloth hangs free.
	var along: float = (next - hip).dot(axis)
	var short: float = THIGH - (next - hip - axis * along).dot(up)
	if short <= 0.0 or along > hip.distance_to(knee):
		return next
	return from + (next + up * short * lifted - from).normalized() * length


# The front hem hangs below the knee and only the cloth above it billows; the
# back one stays off the floor and behind the calf.
static func kept(skeleton: Skeleton3D, side: int, joint: int, k: int, last: bool,
		to_world: Transform3D, from: Vector3, next: Vector3, length: float, floor_y: float) -> Vector3:
	var knee: Vector3 = to_world * skeleton.get_bone_global_pose(joint).origin
	if side > 0:
		var highest: float = knee.y - HEM_UNDER if last else knee.y + BILLOW
		if next.y > highest:
			return at_height(from, next, length, highest)
		return next
	if next.y < floor_y + HEM_CLEAR:
		next = at_height(from, next, length, floor_y + HEM_CLEAR)
	if k > 0 and next.y < knee.y:
		# Behind is against the way the hips face.
		var back: Vector3 = -(to_world.basis * skeleton.get_bone_global_pose(
				maxi(skeleton.find_bone("Hips"), 0)).basis.z).normalized()
		var short: float = CALF - (next - knee).dot(back)
		if short > 0.0:
			next = from + (next + back * short - from).normalized() * length
	return next
