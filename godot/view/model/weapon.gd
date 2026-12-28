# The finished sword. Its blade is a mesh of its own, so that it can be drawn out
# to where the stand-in's point is, which is the reach of the move.
extends Node3D

var _blade: MeshInstance3D
# Where the blade starts and ends along the sword's -z, at rest.
var _from: float
var _to: float


## source lies along -z from the hand; its blade is the vertices past from whose
## color has little green.
func build(source: Mesh, from: float, material: Material) -> void:
	_from = from
	var parts: Array[ArrayMesh] = [ArrayMesh.new(), ArrayMesh.new()]
	for surface: int in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var split: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
		for corner: int in range(0, indices.size(), 3):
			var part: int = 1
			for k: int in 3:
				var v: int = indices[corner + k]
				if colors.is_empty() or colors[v].g >= 0.5 or -vertices[v].z < from - 0.001:
					part = 0
			for k: int in 3:
				split[part].append(indices[corner + k])
				if part == 1:
					_to = maxf(_to, -vertices[indices[corner + k]].z)
		for part: int in 2:
			if split[part].is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = split[part]
			parts[part].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	for part: int in 2:
		var shown := MeshInstance3D.new()
		shown.mesh = parts[part]
		shown.material_override = material
		add_child(shown)
		if part == 1:
			_blade = shown


## How far the point is from the hand at rest.
func rest_length() -> float:
	return _to


## Lies from the hand toward the point, the edge toward edge, all in the space of
## this node's parent.
func lie(hand: Vector3, point: Vector3, edge: Vector3) -> void:
	var along: Vector3 = point - hand
	var length: float = along.length()
	along = along.normalized()
	var side: Vector3 = (edge - along * edge.dot(along)).normalized()
	transform = Transform3D(Basis(side.cross(-along), side, -along), hand)
	var stretch: float = maxf(length - _from, 0.05) / maxf(_to - _from, 0.05)
	_blade.transform = Transform3D(Basis.from_scale(Vector3(1.0, 1.0, stretch)),
			Vector3(0.0, 0.0, -_from * (1.0 - stretch)))
