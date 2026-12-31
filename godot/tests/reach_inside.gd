# Whether a point is inside a drawn figure and how far in, at any depth. Rays go
# out from it and each crossing counts by the side of the face it meets: from
# inside, most ways cross out once more than in. A hole, as at an open neck or
# between two seams, lets a few ways through and no more. How far in is to the
# nearest skin that is itself outside, so any layer under cloth is passed over.
# Also the figure at one pose and which part of the body its skin is. Not a
# suite.
extends RefCounted

var _faces: PackedVector3Array
var _mesh := TriangleMesh.new()
var _made: bool = false


## faces are the posed triangles, three points each.
func _init(faces: PackedVector3Array) -> void:
	_faces = faces
	_made = not faces.is_empty() and _mesh.create_from_faces(faces)


## Each way votes once. Summed over all of them, a few ways down through loose
## skirts, each crossing many single sheets, outvoted the rest.
func holds(p: Vector3) -> bool:
	if not _made:
		return false
	var in_it: int = 0
	var ways: Array[Vector3] = _ways()
	for way: Vector3 in ways:
		var sum: float = 0.0
		for hit: Array in _crossed(p, way):
			sum += hit[1]
		in_it += int(sum > 0.0)
	return in_it * 2 > ways.size()


# [meters from p, +1 or -1 by the side of the face met: more +1 from within].
func _crossed(p: Vector3, way: Vector3) -> Array:
	var out: Array = []
	var from: Vector3 = p
	for step: int in 40:
		var hit: Dictionary = _mesh.intersect_ray(from, way)
		if hit.is_empty():
			break
		# The engine turns the normal it gives toward the ray: the face itself says.
		var f: int = 3 * int(hit.face_index)
		var front: Vector3 = (_faces[f + 2] - _faces[f]).cross(_faces[f + 1] - _faces[f])
		out.append([p.distance_to(hit.position), 1.0 if way.dot(front) > 0.0 else -1.0])
		from = (hit.position as Vector3) + way * 0.00005
	return out


# Twenty-six ways, a little off the axes so that none runs along an edge.
static func _ways() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var span: Array = [-1, 0, 1]
	for x: int in span:
		for y: int in span:
			for z: int in span:
				if x != 0 or y != 0 or z != 0:
					out.append((Vector3(x, y, z).normalized() + Vector3(0.0013, 0.0007, 0.0019)).normalized())
	return out


# Which part of the body skin on this bone belongs to: cloth, cords, the jaw,
# half bones and twists go to the body bone they hang from. A tail stays itself,
# and so does all of an arm and hand: in an arm is not in the trunk.
static func part(skeleton: Skeleton3D, name: String, body: Array[String]) -> String:
	if name.begins_with("Tail"):
		return name
	var at: int = skeleton.find_bone(name)
	while at >= 0 and not skeleton.get_bone_name(at) in body:
		if skeleton.get_bone_name(at).ends_with("UpperArm"):
			return name
		at = skeleton.get_bone_parent(at)
	return name if at < 0 else skeleton.get_bone_name(at)


## A drawn figure at one pose: its triangles to tell inside by, and its points
## with the part of the body each is, to measure to.
class Figure:
	## A point of the skin is on the outside if this far out from it is outside.
	const OFF: float = 0.008

	var stamp: Array = []
	var faces := PackedVector3Array()
	var points := PackedVector3Array()
	var facings := PackedVector3Array()
	var parts := PackedStringArray()
	var inside: RefCounted
	## 0 not looked at yet, 1 on the outside, 2 under cloth or within.
	var _out := PackedByteArray()


	## The point of the outer skin nearest p, or -1. Skin under a jacket, within a
	## mouth or an eyeball is no way out.
	func way_out(p: Vector3) -> int:
		_out.resize(points.size())
		var best: int = -1
		var away: float = INF
		for i: int in points.size():
			var d: float = p.distance_squared_to(points[i])
			if d >= away:
				continue
			if _out[i] == 0:
				_out[i] = 2 if inside.call("holds", points[i] + facings[i] * OFF) else 1
			if _out[i] == 1:
				away = d
				best = i
		return best
