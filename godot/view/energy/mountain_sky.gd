# The Ultimate's sky: pale paper with a few broad washes of ink and rolled
# clouds with drawn edges, spreading out from a point as ink bleeds.
extends MeshInstance3D

const CLOUDS: String = """
// A rolled cloud: round heaps on a flat bottom, each with a curl drawn in it,
// of three shapes; a size below zero mirrors it. Returns how much of it is
// here, and how much ink.
vec2 cloud(sampler2D grain, vec2 p, vec2 at, float size, int kind) {
	vec2 q = (p - at) / abs(size);
	q.x *= sign(size);
	q += (vec2(texture(grain, q * 0.21 + float(kind) * 0.3).r, texture(grain, q * 0.21 + 0.5).r) - 0.5) * 0.16;
	vec3 heap[12] = vec3[](
			// A head with a heap to each side.
			vec3(0.0, 0.05, 0.62), vec3(-0.82, -0.14, 0.42), vec3(0.78, -0.1, 0.48), vec3(0.22, 0.45, 0.4),
			// Long and low.
			vec3(-1.15, -0.2, 0.34), vec3(-0.42, -0.08, 0.46), vec3(0.42, -0.16, 0.38), vec3(1.12, -0.24, 0.27),
			// A tall billow.
			vec3(-0.34, -0.06, 0.5), vec3(0.38, -0.12, 0.44), vec3(0.05, 0.52, 0.46), vec3(-0.16, 1.02, 0.27));
	float d = 9.0;
	float curl = 0.0;
	for (int i = 0; i < 4; i++) {
		vec3 h = heap[kind * 4 + i];
		vec2 r = q - h.xy;
		float far = length(r);
		d = min(d, far - h.z);
		float wound = fract(far * 3.2 - atan(r.y, r.x) / 6.28318);
		curl = max(curl, (1.0 - smoothstep(0.07, 0.14, abs(wound - 0.5))) * step(far, h.z * 0.72)
				* step(0.08, far));
	}
	// Tails: one, two the long one, none the tall one.
	if (kind < 2) {
		d = min(d, max(abs(q.y + 0.34 + 0.05 * sin(q.x * 4.0)) - 0.1 * (1.0 - smoothstep(0.6, 2.6, q.x)),
				abs(q.x - 1.4) - 1.3));
	}
	if (kind == 1) {
		d = min(d, max(abs(q.y - 0.02 - 0.07 * sin(q.x * 3.0)) - 0.07 * (1.0 - smoothstep(-2.4, -0.8, -q.x)),
				abs(q.x + 1.5) - 0.9));
	}
	d = max(d, -(q.y + 0.42));
	float inside = 1.0 - smoothstep(-0.01, 0.02, d);
	float line = 1.0 - smoothstep(0.035, 0.065, abs(d));
	return vec2(max(inside, line), max(line, curl * inside * 0.7));
}
"""

## One cloud on a card, to hang in front of the peak.
const CARD: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform float amount = 1.0;
uniform int shape = 0;
uniform float mirrored = 1.0;
uniform vec3 paper : source_color = vec3(0.82, 0.8, 0.74);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
//CLOUDS
void fragment() {
	vec2 c = cloud(noise, (UV - 0.5) * vec2(5.6, -2.8), vec2(-0.1 * mirrored, -0.2), mirrored, shape);
	ALBEDO = mix(paper * 1.06, vec3(0.05, 0.06, 0.07), c.y * 0.85);
	ALPHA = c.x * amount * 0.96;
}
"""

const CODE: String = """
shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform float amount = 1.0;
uniform float spread = 0.0;
uniform float facing = 0.0;
uniform float drift = 0.0;
uniform vec3 tip = vec3(0.0, 1.0, 0.0);
uniform vec3 paper : source_color = vec3(0.82, 0.8, 0.74);
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 way;
//CLOUDS
// A broad wash: soft within, its lower edge where the brush left it.
float wash(vec2 p, vec2 at, vec2 size) {
	float torn = (texture(noise, p * 0.45).r - 0.5) * 0.7;
	vec2 q = (p - at) / size;
	float body = 1.0 - smoothstep(0.75, 1.05, length(q) + torn);
	return body * (0.55 + 0.45 * smoothstep(0.6, -0.7, q.y + torn));
}

void vertex() { way = normalize(VERTEX); }

void fragment() {
	vec2 p = vec2(mod(atan(way.z, way.x) - facing + 9.42478, 6.28318) - 3.14159,
			asin(clamp(way.y, -1.0, 1.0)));
	vec3 color = paper * (0.975 + 0.05 * texture(noise, p * vec2(0.8, 6.0)).r);
	float ink = max(wash(p, vec2(-0.7, 0.45), vec2(0.45, 0.13)), wash(p, vec2(0.75, 0.33), vec2(0.3, 0.08)) * 0.75);
	ink = max(ink, wash(p, vec2(2.5, 0.3), vec2(0.8, 0.2)));
	color = mix(color, vec3(0.09, 0.105, 0.115), ink * 0.6);
	// Each: where, how big (mirrored below zero) and which of the three shapes.
	vec4 places[6] = vec4[](vec4(-0.52, 0.07, 0.135, 0.0), vec4(0.55, 0.19, -0.068, 1.0),
			vec4(-0.44, 0.31, -0.047, 2.0), vec4(0.36, -0.005, 0.09, 2.0),
			vec4(1.7, 0.12, 0.14, 1.0), vec4(-2.1, 0.18, -0.1, 0.0));
	for (int i = 0; i < 6; i++) {
		vec2 c = cloud(noise, p, places[i].xy + vec2(drift * (i % 2 == 0 ? 1.0 : -1.0), 0.0),
				places[i].z, int(places[i].w));
		color = mix(color, paper * 1.12, c.x);
		color = mix(color, vec3(0.05, 0.06, 0.07), c.y * 0.85);
	}
	ALBEDO = color;
	float far = acos(clamp(dot(way, tip), -1.0, 1.0)) - (texture(noise, p * 0.7).r - 0.5) * 0.14;
	// The bleeding front: a wet line of ink, clean paper behind it.
	float front = smoothstep(spread - 0.09, spread - 0.015, far) * step(spread, 2.6);
	ALBEDO = mix(ALBEDO, vec3(0.035, 0.045, 0.055), front * 0.9);
	ALPHA = amount * (1.0 - smoothstep(spread - 0.012, spread, far)) * smoothstep(-0.12, 0.05, way.y);
}
"""

const Textures := preload("res://view/effects/textures.gd")
const PAPER := Color(0.82, 0.8, 0.74)
## With reduced flashing the paper is dimmer: a full screen of it comes over a
## dark arena.
const DIM_PAPER := Color(0.6, 0.59, 0.55)

var _paint := ShaderMaterial.new()


func _init() -> void:
	var dome := SphereMesh.new()
	dome.radius = 45.0
	dome.height = 90.0
	mesh = dome
	var shader := Shader.new()
	shader.code = CODE.replace("//CLOUDS", CLOUDS)
	_paint.shader = shader
	_paint.render_priority = -2
	_paint.set_shader_parameter("noise", Textures.noise())
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## spread is how far the ink has bled from tip, in radians; facing the level
## angle of the way the camera looks.
func show_at(center: Vector3, tip: Vector3, spread: float, amount: float, facing: float,
		drift: float, reduced: bool) -> void:
	position = center
	visible = spread > 0.0 and amount > 0.0
	_paint.set_shader_parameter("tip", (tip - center).normalized())
	_paint.set_shader_parameter("spread", spread)
	_paint.set_shader_parameter("amount", amount)
	_paint.set_shader_parameter("facing", facing)
	_paint.set_shader_parameter("drift", drift)
	_paint.set_shader_parameter("paper", DIM_PAPER if reduced else PAPER)


## A cloud of one of the three shapes on a card two meters across; its paint's
## "amount" says how much of it shows.
static func card(kind: int, mirrored: bool) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 1.0)
	var shader := Shader.new()
	shader.code = CARD.replace("//CLOUDS", CLOUDS)
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("noise", Textures.noise())
	paint.set_shader_parameter("shape", kind)
	paint.set_shader_parameter("mirrored", -1.0 if mirrored else 1.0)
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
