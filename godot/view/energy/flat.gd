# Flat unlit shapes drawn point by point: cut lines, the beam's lane, the edge
# of a wind slash. Colors above 1 glow.
extends MeshInstance3D

var color := Color.WHITE
var _points := PackedVector3Array()
var _material := StandardMaterial3D.new()


func _init() -> void:
	mesh = ImmediateMesh.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.render_priority = 4
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Two triangles, the corners in turn round the shape.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point: Vector3 in [a, b, c, a, c, d]:
		_points.append(point)


## A straight stroke that thins to nothing at both ends, facing along facing.
func stroke(from: Vector3, to: Vector3, width: float, facing: Vector3) -> void:
	var side: Vector3 = (to - from).cross(facing).normalized() * width * 0.5
	var middle: Vector3 = (from + to) * 0.5
	quad(from, middle + side, to, middle - side)


## Shows what was added since the last call, or nothing.
func flush() -> void:
	var drawn := mesh as ImmediateMesh
	drawn.clear_surfaces()
	visible = not _points.is_empty()
	if not visible:
		return
	_material.albedo_color = color
	drawn.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for point: Vector3 in _points:
		drawn.surface_add_vertex(point)
	drawn.surface_end()
	_points.clear()
