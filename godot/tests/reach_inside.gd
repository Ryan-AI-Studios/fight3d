# Whether a point is inside a drawn figure, at any depth. Rays go out from it in
# 26 ways and each crossing counts by the side of the face it meets: from inside
# most ways cross out once more than in. A hole, as at an open neck or between
# two seams, lets a few ways through and no more. Not a suite.
extends RefCounted

## Skin on bones named so is no way out: an eyeball lies inside the head, and
## sashes, coat skirts and cords hang over parts that are not their own.
const HANGS: Array[String] = ["Eye", "Sash", "Coat", "Cord"]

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
	for way: Vector3 in _ways():
		var from: Vector3 = p
		for step: int in 40:
			var hit: Dictionary = _mesh.intersect_ray(from, way)
			if hit.is_empty():
				break
			# The engine turns the normal it gives toward the ray: the face itself says.
			var f: int = 3 * int(hit.face_index)
			total += 1.0 if way.dot((_faces[f + 2] - _faces[f]).cross(_faces[f + 1] - _faces[f])) > 0.0 else -1.0
			from = (hit.position as Vector3) + way * 0.00005
	return absf(total) > 13.0


# A little off the axes, so that no way runs along an edge.
static func _ways() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for x: int in [-1, 0, 1]:
		for y: int in [-1, 0, 1]:
			for z: int in [-1, 0, 1]:
				if x != 0 or y != 0 or z != 0:
					out.append((Vector3(x, y, z).normalized() + Vector3(0.0013, 0.0007, 0.0019)).normalized())
	return out


# Which part of the body skin on this bone belongs to: the jaw, half bones,
# twists and a trouser leg go to the body bone they hang from. A tail and what
# only hangs stay themselves.
static func part(skeleton: Skeleton3D, name: String, body: Array[String]) -> String:
	if name.begins_with("Tail") or hung(name):
		return name
	var at: int = skeleton.find_bone(name)
	while at >= 0 and not skeleton.get_bone_name(at) in body:
		at = skeleton.get_bone_parent(at)
	return name if at < 0 else skeleton.get_bone_name(at)


static func hung(name: String) -> bool:
	return HANGS.any(func(word: String) -> bool: return name.contains(word))


## A drawn figure at one pose.
class Figure:
	var stamp: Array = []
	var points := PackedVector3Array()
	var bones := PackedStringArray()
	var hangs := PackedByteArray()
	var faces := PackedVector3Array()
	var inside: RefCounted


	func nearest(p: Vector3) -> int:
		var best: int = 0
		var away: float = INF
		for i: int in points.size():
			if hangs[i] == 1:
				continue
			var d: float = p.distance_squared_to(points[i])
			if d < away:
				away = d
				best = i
		return best
