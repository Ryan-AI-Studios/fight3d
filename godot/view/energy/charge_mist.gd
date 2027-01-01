# The mist gathering in a fighter's open hand, growing as the charge is held.
extends MeshInstance3D

const Meshes := preload("res://view/effects/meshes.gd")
const Textures := preload("res://view/effects/textures.gd")
const SHADER := preload("res://view/effects/shaders/mist.gdshader")

## Meters across as the charge starts, and what it grows by for a beam and for a
## thrown shot.
const START: float = 0.3
const GROWS: Array[float] = [0.65, 0.35]


func _init() -> void:
	mesh = Meshes.quad()
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.render_priority = 4
	material.set_shader_parameter("noise", Textures.noise())
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = Meshes.EVERYWHERE
	visible = false


## Meters across at this much of the charge.
static func across(part: float, beam: bool) -> float:
	return START + GROWS[0 if beam else 1] * part


func show_at(at: Vector3, color: Color, part: float, beam: bool, tick: float, heat: float) -> void:
	position = at
	var material := material_override as ShaderMaterial
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("size", across(part, beam))
	material.set_shader_parameter("part", part)
	material.set_shader_parameter("clock", fposmod(tick / 60.0, 1000.0))
	material.set_shader_parameter("power", heat)
	visible = true
