# The ring round the beaten fighter, on the floor, as far as the stroke reaches.
extends MeshInstance3D

const SHADER := preload("res://view/final/ring.gdshader")

const NEAR: float = 0.8
const FAR: float = 0.3
## Metres past the line, so that its soft edge is not cut.
const EDGE: float = 0.2

var _paint := ShaderMaterial.new()
## The reach the mesh was made for: the mesh's own size is rounded.
var _reach: float = -1.0


func _init() -> void:
	_paint.shader = SHADER
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## fade is 0 to 1 over the whole ring.
func lay(at: Vector3, reach: float, near: bool, fade: float) -> void:
	if _reach != reach:
		_reach = reach
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * (reach + EDGE) * 2.0
		mesh = plane
		_paint.set_shader_parameter("reach", reach)
		_paint.set_shader_parameter("size", (reach + EDGE) * 2.0)
	position = at + Vector3.UP * 0.012
	_paint.set_shader_parameter("strength", (NEAR if near else FAR) * fade)
	visible = fade > 0.0


func strength() -> float:
	return float(_paint.get_shader_parameter("strength")) if visible else 0.0
