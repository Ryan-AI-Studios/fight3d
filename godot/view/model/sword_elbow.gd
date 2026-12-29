# Where a person's elbow can be: how it hangs from the line from shoulder to
# hand, and the trunk it cannot pass into. Both are read in the chest's space.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")

## The furthest an elbow goes out from hanging, with the hand low and with the
## arm overhead, and the furthest in, in degrees.
const OUT: float = 75.0
const OUT_UP: float = 100.0
const IN: float = -20.0
## Nearer straight back than this the carried frame gives way to plain down.
const BACK: float = PI / 12.0
## Where an elbow hangs when nothing asks otherwise: down, back and a little out.
const BASE: float = 20.0
## Where along the forearm from the elbow the trunk is minded; nearer the hand is
## the hilt's own place.
const ALONG: Array[float] = [0.0, 0.2, 0.4, 0.6, 0.75]
## Farther than this from the trunk's middle, nothing can be inside it.
const AWAY: float = 0.27
## Half an arm's thickness: how close a bone's middle comes to the trunk.
const ARM: float = 0.03
## An elbow nearer the line than this has no direction: the arm is straight.
const STRAIGHT: float = 0.02
## A slice of the trunk is this tall.
const SLICE: float = 0.05
## The furthest a hilt is moved out from the body, for an arm that is in it.
const FURTHEST: float = 0.14
const BONES: Array[String] = ["Hips", "Spine", "Chest", "UpperChest"]

## The trunk as measured from the model at rest, bottom up: [height, forward of
## the middle, half depth, half width], in the stand-in's space.
var _carried: Array = []
var _count: int = 0
var slices: Array = []


## The two ways an elbow can stand off the line from shoulder to hand: hanging,
## and square to that, outward. side is 1 for the right arm and -1 for the left.
## Hanging is carried along from an arm stretched ahead, where it is down, by the
## shortest turn: back with the arm down, forward with it overhead.
static func ways(shoulder: Vector3, hand: Vector3, chest: Basis, side: float) -> Array[Vector3]:
	var line: Vector3 = (chest.inverse() * (hand - shoulder)).normalized()
	var hang: Vector3 = Quaternion(Vector3.RIGHT, line) * Vector3.DOWN
	# No turn to straight back is the shortest: close to it, down it is.
	var near: float = line.angle_to(Vector3.LEFT)
	if near < BACK:
		var down: Vector3 = _square(Vector3.DOWN, line).normalized()
		hang = hang.rotated(line, hang.signed_angle_to(down, line) * smoothstep(BACK, 0.0, near))
	hang = chest * hang
	return [hang, hang.cross(chest * line).normalized() * side]


## The furthest the elbow of an arm along this line goes out, in degrees.
static func most(shoulder: Vector3, hand: Vector3, chest: Basis) -> float:
	var up: float = (hand - shoulder).normalized().dot(chest.y)
	return lerpf(OUT, OUT_UP, smoothstep(0.0, 0.8, up))


## The angle of the elbow from hanging, out being positive, in degrees, or NAN
## for a straight arm.
static func angle(shoulder: Vector3, elbow: Vector3, hand: Vector3, chest: Basis,
		side: float) -> float:
	var off: Vector3 = _square(elbow - shoulder, (hand - shoulder).normalized())
	if off.length() < STRAIGHT:
		return NAN
	var both: Array[Vector3] = ways(shoulder, hand, chest, side)
	return rad_to_deg(atan2(off.dot(both[1]), off.dot(both[0])))


## What an elbow may do with the hand here: the two ways, hang and out, and the
## least and most angle between them, in radians.
static func span(shoulder: Vector3, hand: Vector3, chest: Basis, side: float) -> Array:
	var both: Array[Vector3] = ways(shoulder, hand, chest, side)
	return [both[0], both[1], deg_to_rad(IN), deg_to_rad(most(shoulder, hand, chest))]


## Which way an elbow asked to stand at this angle goes, in degrees from hanging.
static func toward(limits: Array, asked: float) -> Vector3:
	var within: float = clampf(deg_to_rad(asked), limits[2], limits[3])
	return (limits[0] as Vector3) * cos(within) + (limits[1] as Vector3) * sin(within)


static func pole(shoulder: Vector3, hand: Vector3, chest: Basis, side: float,
		asked: float) -> Vector3:
	return toward(span(shoulder, hand, chest, side), asked)


## The elbow of an arm of these lengths, with the hand here and the elbow so asked.
static func elbow_at(shoulder: Vector3, hand: Vector3, chest: Basis, side: float, asked: float,
		upper: float, lower: float) -> Vector3:
	var to: Vector3 = hand - shoulder
	var span: float = clampf(to.length(), absf(upper - lower) + 0.001, upper + lower - 0.0005)
	var spread: float = acos(clampf(
			(upper * upper + span * span - lower * lower) / (2.0 * upper * span), -1.0, 1.0))
	return shoulder + (to.normalized() * cos(spread)
			+ pole(shoulder, hand, chest, side, asked) * sin(spread)) * upper


## The trunk's bones as posed, for depth(): taken once for many points.
func posed(rig: Rig) -> Array:
	var result: Array = []
	for name: String in BONES:
		var rest: Vector3 = rig.rest(name)
		var back: Basis = rig.turned(name).inverse()
		result.append([Transform3D(back, rest - back * rig.at(name)), [], rest.y])
	# Which bone carries which slice never changes: it is worked out once.
	if _carried.is_empty() or _count != slices.size():
		_count = slices.size()
		_carried = [[], [], [], []]
		for slice: Array in slices:
			var bone: int = 0
			for i: int in BONES.size():
				if result[i][2] <= float(slice[0]) + SLICE * 0.5:
					bone = i
			(_carried[bone] as Array).append(slice)
	for i: int in BONES.size():
		result[i][1] = _carried[i]
	return result


## How deep in meters a point of an arm is inside the trunk.
func depth(trunk: Array, point: Vector3) -> float:
	var deepest: float = 0.0
	for bone: Array in trunk:
		if (bone[1] as Array).is_empty():
			continue
		var local: Vector3 = (bone[0] as Transform3D) * point
		if Vector2(local.x, local.z).length_squared() > AWAY * AWAY:
			continue
		for slice: Array in bone[1]:
			if local.y < float(slice[0]) or local.y >= float(slice[0]) + SLICE:
				continue
			var flat := Vector2(local.x - float(slice[1]), local.z)
			var reach: float = Vector2(flat.x / (float(slice[2]) + ARM),
					flat.y / (float(slice[3]) + ARM)).length()
			if reach < 1.0:
				deepest = maxf(deepest, flat.length() * (1.0 / maxf(reach, 0.05) - 1.0))
	return deepest


## How deep the elbow and forearm are.
func inside(trunk: Array, elbow: Vector3, hand: Vector3) -> float:
	var deepest: float = 0.0
	for share: float in ALONG:
		deepest = maxf(deepest, depth(trunk, elbow.lerp(hand, share)))
	return deepest


## The first angle outward from the asked one that keeps the arm out of the
## trunk, or the furthest out where none does: outward only, so that the elbow
## never crosses from one side of the arm to the other between two poses. The
## forearm near the hand is left to the hand's own place.
func cleared(trunk: Array, shoulder: Vector3, hand: Vector3, chest: Basis, side: float,
		asked: float, upper: float, lower: float) -> float:
	var at := func(angle_at: float) -> float:
		var elbow: Vector3 = elbow_at(shoulder, hand, chest, side, angle_at, upper, lower)
		return maxf(depth(trunk, elbow), depth(trunk, elbow.lerp(hand, 0.35)))
	var far: float = most(shoulder, hand, chest)
	if at.call(asked) <= 0.0 or asked >= far:
		return asked
	var was: float = asked
	while was < far:
		var next: float = minf(was + 10.0, far)
		if at.call(next) <= 0.0:
			# Closed in on, so that the elbow moves smoothly as the pose does.
			for i: int in 6:
				var middle: float = (was + next) * 0.5
				if at.call(middle) <= 0.0:
					next = middle
				else:
					was = middle
			return next
		was = next
	return far


## The slices of a model's trunk, from the vertices its trunk bones carry.
static func measured(rig: Rig) -> Array:
	var found: Dictionary = {}
	var meshes: Array = rig.skeleton.find_children("*", "MeshInstance3D", true, false)
	for mesh: MeshInstance3D in meshes:
		if mesh.skin == null:
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / points.size()
			var trunk: Array = []
			for bind: int in mesh.skin.get_bind_count():
				var named: String = String(mesh.skin.get_bind_name(bind))
				if named == "":
					named = rig.skeleton.get_bone_name(mesh.skin.get_bind_bone(bind))
				trunk.append(named in BONES)
			for i: int in points.size():
				var share: float = 0.0
				for j: int in per:
					share += weights[i * per + j] if trunk[bones[i * per + j]] else 0.0
				if share >= 0.8:
					var at: Vector3 = Rig.QUARTER * points[i] * rig.scale
					(found.get_or_add(floori(at.y / SLICE), []) as Array).append(at)
	var heights: Array = found.keys()
	heights.sort()
	var result: Array = []
	for height: int in heights:
		var all: Array = found[height]
		# A few stray points at the very bottom give no shape.
		if all.size() < 50:
			continue
		var front: float = _most(all, func(p: Vector3) -> float: return p.x)
		var back: float = _most(all, func(p: Vector3) -> float: return -p.x)
		var side: float = _most(all, func(p: Vector3) -> float: return absf(p.z))
		result.append([height * SLICE, (front - back) * 0.5, (front + back) * 0.5, side])
	return result


# Nearly the furthest, so that a single point standing out does not count.
static func _most(points: Array, of: Callable) -> float:
	var values: Array = points.map(of)
	values.sort()
	return values[int(values.size() * 0.97)]


static func _square(vector: Vector3, to: Vector3) -> Vector3:
	return vector - to * vector.dot(to)
