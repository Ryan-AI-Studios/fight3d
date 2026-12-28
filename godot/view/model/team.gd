# Tells two copies of one model apart: the player's color on its cords and lining,
# a colored light on the edges of its clothes, and a glowing outline.
extends RefCounted

const OUTLINE := preload("res://view/model/outline.gdshader")
## The lines of the cloth shader that the color is written in after.
const AFTER_COLOR: String = "float glow = n.z;"
const AFTER_LIGHT: String = "EMISSION += energy_color * energy"
## How strong the light on the edges is.
const EDGE: float = 0.55

## The inside of the cloth is lit as cloth in shade, not left black: each of the
## shader's own figures for it, and what takes its place.
const INSIDE: Array = [["c * .55", "c * .9"], ["mix(1.0, .38, inside)", "mix(1.0, .6, inside)"],
		["ao = clamp(ao, .16, 1.0);", "ao = clamp(ao, mix(.16, .5, back), 1.0);"]]

static var _painted: Dictionary = {}


## code with the player's color written into it, or as it was if it is not the
## cloth shader this knows.
static func painted(code: String) -> String:
	if not code.contains(AFTER_COLOR) or not code.contains(AFTER_LIGHT):
		return code
	# The energy mask marks cords, lining and blade; vertex green 0 is the blade.
	var recolor: String = " c = mix(c, team.rgb * clamp(dot(c, vec3(1.2, 1.6, 0.9)) * 2.0, 0.1, 1.2)," \
			+ " smoothstep(0.3, 0.6, glow) * step(0.5, COLOR.g));"
	var edge: String = "EMISSION += team.rgb * team_edge * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)," \
			+ " 3.0);\n\t"
	for figure: Array in INSIDE:
		code = code.replace(figure[0], figure[1])
	code = code.replace(AFTER_COLOR, AFTER_COLOR + recolor)
	code = code.replace(AFTER_LIGHT, edge + AFTER_LIGHT)
	return code.replace("uniform float energy = 0.0;", "uniform float energy = 0.0;\n" \
			+ "uniform vec4 team : source_color;\nuniform float team_edge = 0.0;")


## materials are one fighter's own, by name.
static func dress(materials: Dictionary, color: Color) -> void:
	for name: String in ["Cloth", "Weapon"]:
		if not materials.has(name):
			continue
		var material: ShaderMaterial = materials[name]
		var shader: Shader = material.shader
		if not _painted.has(shader):
			var made := Shader.new()
			made.code = painted(shader.code)
			_painted[shader] = made
			if made.code == shader.code:
				push_warning("The cloth shader changed: player colors are on the outline only")
		material.shader = _painted[shader]
		material.set_shader_parameter("team", color)
		material.set_shader_parameter("team_edge", EDGE if name == "Cloth" else 0.0)
		material.set_shader_parameter("lining", color.darkened(0.55))
		material.set_shader_parameter("energy_color", color)
		var line := ShaderMaterial.new()
		line.shader = OUTLINE
		line.set_shader_parameter("line", color)
		line.set_shader_parameter("base_tex", material.get_shader_parameter("base_tex"))
		line.set_shader_parameter("blade_px", material.get_shader_parameter("blade_px"))
		material.next_pass = line
