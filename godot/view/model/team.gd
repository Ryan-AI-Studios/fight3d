# Tells the two players' models apart: the player's color on cords and lining, a
# lighter cloth for the second of two alike, and a faint line round the outside.
# The settings are the model shader's own; one a shader lacks does nothing.
extends RefCounted

## The stone copy's line, and the soft glow a fighter using Energy wears.
const OUTLINE := preload("res://view/model/outline.gdshader")
const GLOW := preload("res://view/model/glow.gdshader")
## The glow's copies, from the nearest out: [reach in pixels, how much color].
const GLOWS: Array = [[2.5, 0.5], [5.0, 0.3], [8.5, 0.16], [13.0, 0.07]]
## How much stronger the staff fighter's is: jade on the grey arena shows less.
const JADE_GLOW: float = 1.35
const MASK := preload("res://view/model/outline_mask.gdshader")
## Light of the player's color at glancing angles: on clothes, and on the sword.
const EDGE: Dictionary = {"Cloth": 0.1, "Weapon": 0.03}
## The same light on parts that take nothing else from the player.
const RIM: Dictionary = {"Fur": 0.1, "HeadFur": 0.1, "Staff": 0.03}
## Gloss on woven cloth: under 1, so that dark cloth stays dark in the arena.
const SHEEN: float = 0.45
## What dark woven cloth is multiplied by: slate, not brown, under the warm sun.
const SHADE: Vector3 = Vector3(0.7, 0.74, 0.9)
## How much further the inside of cloth is lifted out of shadow, from 0 to 1.
const INSIDE_LIGHT: float = 0.35
## A blade's own light, the same for both players' swords.
const BLADE: float = 0.6
## How far the second of two alike fighters' cloth turns ash grey.
const TINT: float = 0.7

static var _made: Dictionary = {}


## materials are one fighter's own, by name. number is its player, from 0, and
## tinted gives it the lighter cloth. Returns its outlines, which start off: each
## is a material and the passes to hang on it.
static func dress(materials: Dictionary, color: Color, number: int, tinted: bool) -> Array[Array]:
	var lines: Array[Array] = []
	var stronger: float = JADE_GLOW if materials.has("Staff") else 1.0
	for name: String in materials:
		var material: ShaderMaterial = materials[name]
		if EDGE.has(name):
			material.set_shader_parameter("team_color", color)
			material.set_shader_parameter("team", 1.0)
			material.set_shader_parameter("team_edge", EDGE[name])
			material.set_shader_parameter("lining", color.darkened(0.55))
			material.set_shader_parameter("energy_color", color)
			material.set_shader_parameter("inside_light", INSIDE_LIGHT)
			material.set_shader_parameter("cloth_sheen", SHEEN)
			material.set_shader_parameter("cloth_shade", SHADE)
			material.set_shader_parameter("blade_light", BLADE if name == "Weapon" else 0.0)
			material.set_shader_parameter("cloth_tint_amount", TINT if tinted and name == "Cloth" else 0.0)
		elif RIM.has(name):
			material.set_shader_parameter("team_color", color)
			material.set_shader_parameter("team_edge", RIM[name])
		var mask: ShaderMaterial = _pass(MASK, number, material)
		mask.render_priority = 1
		# Hair is made of cards, which a swollen copy would outline one by one, and
		# the eyes' normals carry the height of the lid, not a way to swell.
		if name != "Hair" and name != "Eyes":
			var last: ShaderMaterial = mask
			for i: int in GLOWS.size():
				var glow: ShaderMaterial = _pass(GLOW, number, material)
				glow.render_priority = 2 + i
				glow.set_shader_parameter("line", color)
				glow.set_shader_parameter("width", GLOWS[i][0])
				glow.set_shader_parameter("amount", GLOWS[i][1] * stronger)
				last.next_pass = glow
				last = glow
		# Hair still marks its pixels, so no other part's line crosses it.
		lines.append([material, mask])
	return lines


## A copy of a material for a mesh of hair cards, which the outline would draw
## card by card. It still marks its pixels, so no other part's line crosses it.
static func unlined(lines: Array[Array], material: ShaderMaterial) -> ShaderMaterial:
	var copy: ShaderMaterial = material.duplicate()
	for pair: Array in lines:
		if pair[0] == material:
			var mask: ShaderMaterial = (pair[1] as ShaderMaterial).duplicate()
			mask.next_pass = null
			lines.append([copy, mask])
			break
	return copy


## A copy of each material for one mesh, so that no outline swells every tuft;
## unlined copies keep their mark. A copy of one in a lit list is lit with it.
static func copies(lines: Array[Array], mesh: MeshInstance3D, bare: bool,
		lit: Array[Array]) -> void:
	for surface: int in mesh.mesh.get_surface_count():
		var of: ShaderMaterial = mesh.get_surface_override_material(surface)
		if of == null:
			continue
		var own: ShaderMaterial = unlined(lines, of) if bare else of.duplicate()
		mesh.set_surface_override_material(surface, own)
		for list: Array in lit:
			if list.has(of):
				list.append(own)


## A line of this color round the outside of a figure all in these materials, on
## from the start, as the stone copy wears it. number is past the players' own, so
## that its marks are apart from theirs. Returns the line's materials.
static func ring(materials: Dictionary, number: int, color: Color) -> Array[ShaderMaterial]:
	var lines: Array[ShaderMaterial] = []
	for name: String in materials:
		var material: ShaderMaterial = materials[name]
		var mask: ShaderMaterial = _pass(MASK, number, material)
		mask.render_priority = 1
		# Not round hair cards or eyes, as on a fighter.
		if name != "Hair" and name != "Eyes":
			var line: ShaderMaterial = _pass(OUTLINE, number, material)
			line.render_priority = 2
			line.set_shader_parameter("line", color)
			mask.next_pass = line
			lines.append(line)
		material.next_pass = mask
	return lines


## Where the fighter's charging hand is, in the world, for a brighter glow there.
static func hand(lines: Array[Array], at: Vector3, held: bool, show: float = 1.0) -> void:
	for pair: Array in lines:
		var glow := (pair[1] as ShaderMaterial).next_pass as ShaderMaterial
		while glow != null:
			glow.set_shader_parameter("hand", at)
			glow.set_shader_parameter("held", 1.0 if held else 0.0)
			glow.set_shader_parameter("show", show)
			glow = glow.next_pass as ShaderMaterial


## The outline is off in play; a fighter using Energy gets it.
static func outline(lines: Array[Array], on: bool) -> void:
	for pair: Array in lines:
		(pair[0] as ShaderMaterial).next_pass = pair[1] if on else null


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
