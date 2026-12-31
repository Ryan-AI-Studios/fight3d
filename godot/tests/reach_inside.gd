# Whether a point is inside a drawn figure and how far in, at any depth. Rays go
# out from it and each crossing counts by the side of the face it meets: from
# inside most ways cross out once more than in. A hole, as at an open neck or
# between two seams, lets a few ways through and no more. The way out is where a
# ray has left everything it was in, so skin under cloth or a jacket is passed
# over. Also the figure at one pose and which part of the body its skin is. Not a
# suite.
extends RefCounted

var _faces: PackedVector3Array
var _mesh := TriangleMesh.new()
var _made: bool = false


## faces are the posed triangles, three points each.
func _init(faces: PackedVector3Array) -> void:
	_faces = faces
	_made = not faces.is_empty() and _mesh.create_from_faces(faces)


func holds(p: Vector3) -> bool:
	if not _made:
		return false
	var total: float = 0.0
	var ways: Array[Vector3] = _ways(1)
	for way: Vector3 in ways:
		for hit: Array in _crossed(p, way):
			total += hit[1]
	return absf(total) > ways.size() * 0.5


## [meters, triangle] of the shortest way out of a figure that holds p, or
## [INF, -1]. The ways stand some 25 degrees apart, so it reads a tenth long at
## most.
func way_out(p: Vector3) -> Array:
	var best: float = INF
	var through: int = -1
	for way: Vector3 in _ways(2):
		var crossed: Array = _crossed(p, way)
		var left: float = 0.0
		for hit: Array in crossed:
			left += hit[1]
		for hit: Array in crossed:
			if left <= 0.0:
				break
			left -= hit[1]
			if left <= 0.0 and float(hit[0]) < best:
				best = hit[0]
				through = hit[2]
	return [best, through]


# [meters from p, +1 out through a face or -1 in, triangle], near to far.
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
		out.append([p.distance_to(hit.position), 1.0 if way.dot(front) > 0.0 else -1.0, int(hit.face_index)])
		from = (hit.position as Vector3) + way * 0.00005
	return out


# The ways to the outer points of a cube of this half width, each once, made a
# little off the axes so that none runs along an edge.
static func _ways(half: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var span: Array = range(-half, half + 1)
	for x: int in span:
		for y: int in span:
			for z: int in span:
				if maxi(maxi(absi(x), absi(y)), absi(z)) == half:
					out.append((Vector3(x, y, z).normalized() + Vector3(0.0013, 0.0007, 0.0019)).normalized())
	return out


# Which part of the body skin on this bone belongs to: cloth, cords, the jaw,
# half bones and twists go to the body bone they hang from. A tail stays itself.
static func part(skeleton: Skeleton3D, name: String, body: Array[String]) -> String:
	if name.begins_with("Tail"):
		return name
	var at: int = skeleton.find_bone(name)
	while at >= 0 and not skeleton.get_bone_name(at) in body:
		at = skeleton.get_bone_parent(at)
	return name if at < 0 else skeleton.get_bone_name(at)


## A drawn figure at one pose: its triangles, and the part of the body each is.
class Figure:
	var stamp: Array = []
	var faces := PackedVector3Array()
	var parts := PackedStringArray()
	var inside: RefCounted
