# How far a fighter's staff is inside his own trunk, neck or head, by the
# finished model's surface: the skinned vertices and the way each faces.
extends RefCounted

const BONES: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
		"LeftShoulder", "RightShoulder"]
## Meters between the places along the staff looked at.
const STEP: float = 0.02
## A surface farther than this says nothing about a place.
const NEAR: float = 0.2
## The nearest vertices that have a say, so that one odd one has none.
const ASKED: int = 5

# For each mesh surface: the skin, its points, normals, and each point's bones
# and weights.
var _of: Array = []
## Places along the staff that had a surface to measure, in all calls so far.
var measured: int = 0
var _skeleton: Skeleton3D


func _init(model: Node3D, parts: Array[String] = BONES) -> void:
	_skeleton = model.get("skeleton")
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var skin: Skin = mesh.skin
		if skin == null or not mesh.is_visible_in_tree():
			continue
		var bones: Array[int] = []
		var counts: Array[bool] = []
		for i: int in skin.get_bind_count():
			var bone: int = skin.get_bind_bone(i)
			if bone < 0:
				bone = _skeleton.find_bone(skin.get_bind_name(i))
			bones.append(bone)
			counts.append(_skeleton.get_bone_name(bone) in parts)
		for surface: int in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = index.size() / points.size()
			var kept: Array = []
			for v: int in points.size():
				var most: int = v * per
				for k: int in range(v * per, v * per + per):
					if weights[k] > weights[most]:
						most = k
				if counts[index[most]]:
					kept.append([points[v], normals[v], index.slice(v * per, v * per + per),
							weights.slice(v * per, v * per + per)])
			if not kept.is_empty():
				_of.append([skin, bones, kept])


## Meters the staff's skin is inside, at its deepest, and how far along the staff
## from the end given first that is. INF where the model gave no surface at all,
## so that no test takes that for clear; a staff far from him is clear.
func deepest(from: Vector3, to: Vector3, radius: float) -> Vector2:
	var places := PackedVector3Array()
	var steps: int = ceili(from.distance_to(to) / STEP)
	for i: int in steps + 1:
		places.append(from.lerp(to, float(i) / steps))
	var near: Array = []
	for place: Vector3 in places:
		near.append([])
	var line: Vector3 = to - from
	for of: Array in _of:
		var poses: Array[Transform3D] = []
		var skin: Skin = of[0]
		for i: int in skin.get_bind_count():
			poses.append(_skeleton.global_transform * _skeleton.get_bone_global_pose(of[1][i])
					* skin.get_bind_pose(i))
		for point: Array in of[2]:
			var index: PackedInt32Array = point[2]
			var weights: PackedFloat32Array = point[3]
			var at := Vector3.ZERO
			var facing := Vector3.ZERO
			for k: int in index.size():
				if weights[k] > 0.0:
					at += weights[k] * (poses[index[k]] * (point[0] as Vector3))
					facing += weights[k] * (poses[index[k]].basis * (point[1] as Vector3))
			var along: float = clampf((at - from).dot(line) / line.length_squared(), 0.0, 1.0)
			if at.distance_to(from + line * along) > NEAR:
				continue
			facing = facing.normalized()
			var first: int = maxi(0, floori((along - NEAR / line.length()) * steps))
			for i: int in range(first, mini(steps + 1, ceili((along + NEAR / line.length()) * steps) + 1)):
				var far: float = places[i].distance_to(at)
				var list: Array = near[i]
				if far > NEAR or list.size() == ASKED and far >= list[-1].x:
					continue
				var new := Vector2(far, (places[i] - at).dot(facing))
				var j: int = list.size()
				while j > 0 and list[j - 1].x > far:
					j -= 1
				list.insert(j, new)
				if list.size() > ASKED:
					list.pop_back()
	var out := Vector2(-NEAR, 0.0)
	for i: int in steps + 1:
		if near[i].size() < ASKED:
			continue
		measured += 1
		var sides: Array[float] = []
		for one: Vector2 in near[i]:
			sides.append(one.y)
		sides.sort()
		var depth: float = radius - sides[ASKED >> 1]
		if depth > out.x:
			out = Vector2(depth, from.distance_to(places[i]))
	return out if not _of.is_empty() else Vector2(INF, 0.0)
