# Flat unlit shapes drawn point by point: cut lines, the beam's lane, the edge
# of a wind slash. Colors above 1 glow. None has a border: each thins to nothing
# at its sides.
extends MeshInstance3D

var color := Color.WHITE
var _points := PackedVector3Array()
## How much of the color each point has, 0 to 1.
var _amounts := PackedFloat32Array()
var _material := StandardMaterial3D.new()


func _init() -> void:
	mesh = ImmediateMesh.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	_material.render_priority = 4
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Two triangles, the corners in turn round the shape, each with its amount.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		amounts: Array = [1.0, 1.0, 1.0, 1.0]) -> void:
	for corner: int in [0, 1, 2, 0, 2, 3]:
		_points.append([a, b, c, d][corner])
		_amounts.append(amounts[corner])


## A straight stroke that thins to nothing at both ends, facing along facing.
## It is half there at the given width, whole near its middle.
func stroke(from: Vector3, to: Vector3, width: float, facing: Vector3) -> void:
	var side: Vector3 = (to - from).cross(facing).normalized() * width * 0.5
	var middle: Vector3 = (from + to) * 0.5
	for way: Vector3 in [side, -side]:
		var inner: Vector3 = middle + way * 0.4
		var outer: Vector3 = middle + way * 1.6
		quad(from, inner, to, middle)
		quad(from, outer, to, inner, [1.0, 0.0, 1.0, 1.0])


## The blade of a wind from tip a to tip b: a soft front, and its light thinning
## away as far behind as back_a and back_b.
func blade(a: Vector3, b: Vector3, way: Vector3, back_a: float, back_b: float) -> void:
	_fade(a, b, b + way * 0.04, a + way * 0.04)
	_fade(a, b, b - way * back_b * 1.7, a - way * back_a * 1.7)


## A strip on the floor from low to far, side its half width, each side of it
## thinning to nothing over the last soft meters and ending there.
func lane(low: Vector3, far: Vector3, side: Vector3, soft: float) -> void:
	var in_by: Vector3 = side.normalized() * minf(soft, side.length())
	quad(low - side + in_by, far - side + in_by, far + side - in_by, low + side - in_by)
	for way: float in [1.0, -1.0]:
		var edge: Vector3 = side * way
		var inner: Vector3 = edge - in_by * way
		_fade(low + inner, far + inner, far + edge, low + edge)


# A band whole along a-b and gone along c-d.
func _fade(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	quad(a, b, c, d, [1.0, 1.0, 0.0, 0.0])


## Shows what was added since the last call, or nothing.
func flush() -> void:
	var drawn := mesh as ImmediateMesh
	drawn.clear_surfaces()
	visible = not _points.is_empty()
	if not visible:
		return
	_material.albedo_color = color
	drawn.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in _points.size():
		drawn.surface_set_color(Color(1.0, 1.0, 1.0, _amounts[i]))
		drawn.surface_add_vertex(_points[i])
	drawn.surface_end()
	_points.clear()
	_amounts.clear()
