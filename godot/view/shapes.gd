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


## Lays a unit cylinder from one point to another.
static func stretch(tube: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var span: Vector3 = to - from
	var length: float = maxf(span.length(), 0.01)
	# Where the two ends all but meet there is no direction to take.
	var up: Vector3 = span.normalized() if span.length() > 0.001 else Vector3.UP
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	tube.transform = Transform3D(Basis(side, up * length, side.cross(up)), (from + to) * 0.5)


## A blade's direction, lifted as far as its point needs to clear the floor at
## lowest. Takes and returns directions in the body's space.
static func above_floor(body: Node3D, hand: Vector3, direction: Vector3, reach: float,
		lowest: float) -> Vector3:
	var held: Vector3 = body.transform * hand
	var way: Vector3 = body.basis * direction
	if held.y + way.y * reach >= lowest:
		return direction
	var rise: float = clampf((lowest - held.y) / reach, -1.0, 1.0)
	var flat := Vector2(way.x, way.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector2.RIGHT
	flat *= sqrt(1.0 - rise * rise)
	return body.basis.inverse() * Vector3(flat.x, rise, flat.y)
