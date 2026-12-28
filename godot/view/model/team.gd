# Tells the two players' models apart: the player's color on cords and lining, a
# lighter cloth for the second of two alike, and a faint line round the outside.
# The settings are the model shader's own; one a shader lacks does nothing.
extends RefCounted

const OUTLINE := preload("res://view/model/outline.gdshader")
const MASK := preload("res://view/model/outline_mask.gdshader")
## The outline's strength in play, and while the fighter uses Energy.
const FAINT: float = 0.35
const FULL: float = 1.0
## Light of the player's color at glancing angles: on clothes, and on the sword.
const EDGE: Dictionary = {"Cloth": 0.3, "Weapon": 0.04}
## The least brightness of a blade, so both players' swords shine alike.
const BLADE: float = 0.9
## How far the second of two alike fighters' cloth turns ash grey.
const TINT: float = 0.85

static var _made: Dictionary = {}


## materials are one fighter's own, by name. number is its player, from 0, and
## tinted gives it the lighter cloth. Returns its outlines, to set their strength.
static func dress(materials: Dictionary, color: Color, number: int,
		tinted: bool) -> Array[ShaderMaterial]:
	var lines: Array[ShaderMaterial] = []
	for name: String in materials:
		var material: ShaderMaterial = materials[name]
		if EDGE.has(name):
			material.set_shader_parameter("team_color", color)
			material.set_shader_parameter("team", 1.0)
			material.set_shader_parameter("team_edge", EDGE[name])
			material.set_shader_parameter("lining", color.darkened(0.55))
			material.set_shader_parameter("energy_color", color)
			material.set_shader_parameter("inside_light", 1.0)
			material.set_shader_parameter("blade_light", BLADE if name == "Weapon" else 0.0)
			material.set_shader_parameter("cloth_tint_amount", TINT if tinted and name == "Cloth" else 0.0)
		var mask: ShaderMaterial = _pass(MASK, number, material)
		mask.render_priority = 1
		material.next_pass = mask
		# Hair is made of cards, which a swollen copy would outline one by one.
		if name != "Hair":
			var line: ShaderMaterial = _pass(OUTLINE, number, material)
			line.render_priority = 2
			line.set_shader_parameter("line", color)
			line.set_shader_parameter("strength", FAINT)
			mask.next_pass = line
			lines.append(line)
	return lines


static func _pass(source: Shader, number: int, of: ShaderMaterial) -> ShaderMaterial:
	var key: String = "%s%d" % [source.resource_path, number]
	if not _made.has(key):
		var shader := Shader.new()
		shader.code = source.code.replace("REF;", "%d;" % (number + 1))
		_made[key] = shader
	var material := ShaderMaterial.new()
	material.shader = _made[key]
	material.set_shader_parameter("base_tex", of.get_shader_parameter("base_tex"))
	var blade: Variant = of.get_shader_parameter("blade_px")
	material.set_shader_parameter("blade_px", blade if blade != null else 0.0)
	return material
