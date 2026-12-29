# The shape of a model's trunk and head, measured from its meshes at rest.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const BONES: Array[String] = ["Hips", "Spine", "Chest", "UpperChest"]
## A slice of the trunk is this tall.
const SLICE: float = 0.05


## The ball round a model's head and hair, from the vertices its head bone
## carries: [middle from the bone, radius].
static func head_of(rig: Rig) -> Array:
	var found: Array = _carried_by(rig, ["Head"])
	if found.size() < 50:
		return [Vector3.ZERO, 0.0]
	var middle := Vector3.ZERO
	var half := Vector3.ZERO
	for axis: int in 3:
		var values: Array = found.map(func(p: Vector3) -> float: return p[axis])
		values.sort()
		var least: float = values[int(values.size() * 0.02)]
		var most: float = values[int(values.size() * 0.98)]
		middle[axis] = (least + most) * 0.5
		half[axis] = (most - least) * 0.5
	return [middle - rig.rest("Head"), (half.x + half.y + half.z) / 3.0]


# The model's vertices that these bones carry, at rest in the stand-in's space.
static func _carried_by(rig: Rig, bones_named: Array) -> Array:
	var found: Array = []
	for mesh: MeshInstance3D in rig.skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null:
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / points.size()
			var wanted: Array = []
			for bind: int in mesh.skin.get_bind_count():
				var named: String = String(mesh.skin.get_bind_name(bind))
				if named == "":
					named = rig.skeleton.get_bone_name(mesh.skin.get_bind_bone(bind))
				wanted.append(named in bones_named)
			for i: int in points.size():
				var share: float = 0.0
				for j: int in per:
					share += weights[i * per + j] if wanted[bones[i * per + j]] else 0.0
				if share >= 0.8:
					found.append(Rig.QUARTER * points[i] * rig.scale)
	return found


## The slices of a model's trunk, from the vertices its trunk bones carry.
static func trunk_of(rig: Rig) -> Array:
	var found: Dictionary = {}
	for at: Vector3 in _carried_by(rig, BONES):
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
