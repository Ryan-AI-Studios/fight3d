# The light of an Ultimate's click, kept gentle for eyes that flashing harms: it
# brightens once and then only fades. With reduced flash it brightens more slowly
# and not as far.
extends MeshInstance3D

const Meshes := preload("res://view/effects/meshes.gd")
const SHADER := preload("res://view/effects/shaders/burst.gdshader")

## Ticks to brighten and then to fade, and how bright, as usual and reduced.
const RISE: Array[float] = [3.0, 12.0]
const FADE: float = 33.0
const PEAK: Array[float] = [1.0, 0.15]


func _init() -> void:
	mesh = Meshes.quad()
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.render_priority = 3
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = Meshes.EVERYWHERE
	visible = false


## How bright it is this many ticks after the click.
static func level(since: float, calm: bool) -> float:
	var which: int = int(calm)
	if since < 0.0:
		return 0.0
	if since < RISE[which]:
		return PEAK[which] * smoothstep(0.0, RISE[which], since)
	return PEAK[which] * (1.0 - smoothstep(0.0, FADE, since - RISE[which]))


func show_at(at: Vector3, since: float, color: Color, calm: bool) -> void:
	var light: float = level(since, calm)
	visible = light > 0.0
	if not visible:
		return
	position = at
	var material := material_override as ShaderMaterial
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("level", light)
	material.set_shader_parameter("ring", clampf(since / (FADE * 0.8), 0.0, 1.0))
