# Small mesh builders shared by the stand-in bodies, the arena and the debug view.
extends RefCounted


static func material(color: Color, glow: float = 0.0) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	if color.a < 1.0:
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		result.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		result.emission_enabled = true
		result.emission = color
		result.emission_energy_multiplier = glow
	return result


static func add(parent: Node3D, mesh: PrimitiveMesh, paint: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	mesh.material = paint
	node.mesh = mesh
	node.position = at
	parent.add_child(node)
	return node


static func box(parent: Node3D, size: Vector3, paint: Material, at: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(parent, mesh, paint, at)


static func capsule(parent: Node3D, radius: float, height: float, paint: Material,
		at: Vector3) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = maxf(height, radius * 2.0)
	return add(parent, mesh, paint, at)


static func cylinder(parent: Node3D, radius: float, height: float, paint: Material,
		at: Vector3) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return add(parent, mesh, paint, at)


static func joint(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node
