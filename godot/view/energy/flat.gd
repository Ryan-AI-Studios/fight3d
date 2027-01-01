# Flat unlit shapes drawn point by point: cut lines, the beam's lane, the edge
# of a wind slash. Colors above 1 glow. None has a border: each thins to nothing
# at its sides.
extends MeshInstance3D

## Along a torn cut's arm: how far, how wide, how bright.
const STATIONS: Array = [[0.0, 1.0, 1.0], [0.25, 0.8, 0.72], [0.5, 0.65, 0.42], [0.75, 0.55, 0.17],
		[1.0, 0.45, 0.0]]
## Across it: how far to the side, in widths, and how bright.
const ACROSS: Array = [[-1.8, 0.0], [-0.9, 0.16], [-0.4, 0.55], [0.0, 1.0], [0.4, 0.55], [0.9, 0.16],
		[1.8, 0.0]]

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


# Triangles, three corners each, each corner with its amount.
func _corners(points: Array, amounts: Array) -> void:
	for i: int in points.size():
		_points.append(points[i])
		_amounts.append(amounts[i])


## A straight stroke that thins to nothing at both ends, facing along facing.
## It is half there at the given width, whole near its middle.
func stroke(from: Vector3, to: Vector3, width: float, facing: Vector3) -> void:
	var side: Vector3 = (to - from).cross(facing).normalized() * width * 0.5
	var middle: Vector3 = (from + to) * 0.5
	for way: Vector3 in [side, -side]:
		var inner: Vector3 = middle + way * 0.4
		var outer: Vector3 = middle + way * 1.6
		quad(from, inner, to, middle)
		# Two triangles outside the inner one, meeting along inner to outer: a
		# four-cornered band there would be a dart, its halves over each other.
		_corners([from, outer, inner, inner, outer, to], [1.0, 0.0, 1.0, 1.0, 0.0, 1.0])


## A cut of light opening both ways from middle, half its longest reach: whole at
## the middle, gone at both ends and both sides. Each end is its own length and
## torn into tongues, the same every time for the same number.
func torn(middle: Vector3, along: Vector3, half: float, width: float, facing: Vector3,
		number: int) -> void:
	var side: Vector3 = along.cross(facing).normalized() * width
	for end: int in 2:
		var way: Vector3 = along * half * (1.0 if end == 0 else -1.0)
		var seed: int = number * 2 + end
		_tongue(middle, way * lerpf(0.72, 1.1, _chance(seed)), side, 1.0, 1.0)
		# Two thinner ones leave it part way out, one each side, and end elsewhere.
		for k: int in 2:
			var off: float = 1.0 if k == 0 else -1.0
			var from: float = lerpf(0.3, 0.55, _chance(seed * 5 + k))
			var reach: float = lerpf(0.75, 1.15, _chance(seed * 7 + k + 3))
			_tongue(middle + way * from + side * off * 0.3,
					way * (reach - from) + side * off * 0.9, side * 0.4, 0.4, 0.0)


# One arm of light from at to at + way, side its width at the root: thinning and
# fading along it, and fading to nothing to each side. root is how much of it
# there is where it starts: a branch comes out of nothing.
func _tongue(at: Vector3, way: Vector3, side: Vector3, amount: float, root: float) -> void:
	for n: int in STATIONS.size() - 1:
		var near: Array = STATIONS[n]
		var far: Array = STATIONS[n + 1]
		var from: float = amount * near[2] * (root if n == 0 else 1.0)
		for k: int in ACROSS.size() - 1:
			var low: Array = ACROSS[k]
			var high: Array = ACROSS[k + 1]
			quad(at + way * near[0] + side * near[1] * low[0], at + way * far[0] + side * far[1] * low[0],
					at + way * far[0] + side * far[1] * high[0], at + way * near[0] + side * near[1] * high[0],
					[from * low[1], amount * far[2] * low[1], amount * far[2] * high[1], from * high[1]])


static func _chance(number: int) -> float:
	return fposmod(sin(number * 12.9898) * 43758.5453, 1.0)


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


## Shows a shape built once, moved and stretched by at, in today's color. A shape of
## many points is too slow to build again every frame.
func place(at: Transform3D) -> void:
	_material.albedo_color = color
	transform = at
	visible = true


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
