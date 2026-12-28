# Puts the three fighter shaders on a model. The same call serves the stand-ins
# and real models: base color, packed map, signature color, then energy.
extends RefCounted

const Textures := preload("res://view/effects/textures.gd")

const SHADERS: Array[Shader] = [
	preload("res://view/effects/shaders/anime.gdshader"),
	preload("res://view/effects/shaders/donghua.gdshader"),
	preload("res://view/effects/shaders/manhwa.gdshader"),
]
const OUTLINE := preload("res://view/effects/shaders/outline.gdshader")
## Per style: line width in pixels, its color, and how much it varies.
const LINES: Array = [
	[2.2, Color(0.012, 0.014, 0.035), 0.0],
	[1.7, Color(0.03, 0.07, 0.075), 0.35],
	[3.8, Color(0.008, 0.004, 0.012), 0.75],
]

static var _solids: Dictionary = {}


static func make(style: int, base: Texture2D, map: Texture2D, signature: Color) -> ShaderMaterial:
	var line := ShaderMaterial.new()
	line.shader = OUTLINE
	line.set_shader_parameter("width", LINES[style][0])
	line.set_shader_parameter("ink", LINES[style][1])
	line.set_shader_parameter("variation", LINES[style][2])
	var result := ShaderMaterial.new()
	result.shader = SHADERS[style]
	result.set_shader_parameter("base_tex", base)
	# A model without a packed map gets the neutral one, not an all-black map.
	result.set_shader_parameter("packed_tex", map if map != null else packed(0.0, 0.0))
	result.set_shader_parameter("grain", Textures.noise())
	result.set_shader_parameter("signature", signature)
	result.next_pass = line
	return result


## A one-color texture, kept so the same color is only made once.
static func solid(color: Color, linear: bool = false) -> ImageTexture:
	var key: String = "%s %s" % [color.to_html(), linear]
	if not _solids.has(key):
		var image: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		image.fill(color)
		_solids[key] = ImageTexture.create_from_image(image)
	return _solids[key]


## Packed map (red 0.5 is no shadow bias) and the given shine and energy marking.
static func packed(shine: float, glow: float) -> ImageTexture:
	return solid(Color(0.5, shine, glow), true)
