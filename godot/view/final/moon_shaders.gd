# The drawings of Up You Go: the night sky with its painted stars, the moon and
# the clouds.
extends RefCounted

const InkSky := preload("res://view/energy/mountain_sky.gd")

const SKY_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform float amount = 0.0;
uniform float whole = 0.0;
uniform float stars = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// Squares of stars round the sky: a whole number, about 11 to the radian.
const float STAR_COLUMNS = 69.0;
varying vec3 way;
void vertex() { way = normalize(VERTEX); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 17431.7); }
void fragment() {
	// Once round the sky, from 0 to 1. Everything read across it repeats a whole
	// number of times, and at one level of detail, so no line shows where it ends.
	float round_sky = atan(way.z, way.x) / TAU + 0.5;
	float up = asin(clamp(way.y, -1.0, 1.0));
	// One slow wash, dark at the top and lighter below.
	float high = smoothstep(-0.3, 0.45,
			way.y + (textureLod(noise, vec2(round_sky * 2.0, up * 0.3), 0.0).r - 0.5) * 0.08);
	vec3 color = mix(vec3(0.07, 0.1, 0.2), vec3(0.018, 0.028, 0.075), high);
	color *= 0.97 + 0.06 * textureLod(noise, vec2(round_sky * 5.0, up * 5.0), 0.0).r;
	// Painted stars: a dot with four short strokes, one to some of the squares.
	vec2 square = vec2(round_sky * STAR_COLUMNS, up * 11.0);
	vec2 cell = floor(square);
	cell.x = mod(cell.x, STAR_COLUMNS);
	vec2 q = fract(square) - 0.5 - (vec2(hash(cell + 3.0), hash(cell + 7.0)) - 0.5) * 0.6;
	float rays = max(1.0 - smoothstep(0.004, 0.014, abs(q.x) + abs(q.y) * 0.1),
			1.0 - smoothstep(0.004, 0.014, abs(q.y) + abs(q.x) * 0.1));
	float star = max(1.0 - smoothstep(0.018, 0.035, length(q)), rays * step(length(q), 0.09));
	ALBEDO = mix(color, vec3(0.55, 0.58, 0.62), star * step(0.8, hash(cell)) * stars);
	ALPHA = amount * max(smoothstep(-0.12, 0.04, way.y), whole);
}
"""

## The moon, ink washed: broad soft greys, a few brushed craters, a darker rim
## and a faint halo. A card turned to the camera.
const MOON_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform float amount = 1.0;
uniform float white = 1.0;
uniform float speck = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
float wash(vec2 p, vec2 at, vec2 size, float torn) {
	return 1.0 - smoothstep(0.3, 1.1, length((p - at) / size) + torn);
}
// Part of a ring drawn with one brush stroke, thick in its middle.
float crater(vec2 p, vec2 at, float radius, float turn, float shake) {
	vec2 q = p - at;
	float round_it = sin(atan(q.y, q.x) + turn);
	float thick = 0.006 + 0.02 * max(round_it, 0.0);
	float off = abs(length(q) - radius + shake * 0.035);
	return (1.0 - smoothstep(thick * 0.5, thick, off)) * smoothstep(-0.65, 0.15, round_it);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.5;
	float grain = texture(noise, p * 0.8).r - 0.5;
	float far = length(p) + grain * 0.02;
	float torn = (texture(noise, p * 0.55 + 0.2).r - 0.5) * 0.9;
	float grey = 0.36 * wash(p, vec2(-0.35, -0.22), vec2(0.55, 0.32), torn);
	grey = max(grey, 0.26 * wash(p, vec2(0.28, 0.34), vec2(0.42, 0.52), torn));
	grey = max(grey, 0.3 * wash(p, vec2(-0.12, 0.6), vec2(0.62, 0.26), -torn));
	grey = max(grey, 0.2 * wash(p, vec2(0.46, -0.46), vec2(0.36, 0.3), torn));
	float shake = texture(noise, p * 3.0).r - 0.5;
	float ring = max(crater(p, vec2(-0.5, -0.05), 0.15, 0.7, shake),
			crater(p, vec2(-0.16, -0.6), 0.09, 2.4, shake));
	ring = max(ring, crater(p, vec2(-0.08, 0.14), 0.22, 4.0, shake));
	ring = max(ring, crater(p, vec2(-0.55, 0.45), 0.07, 1.3, shake));
	ring = max(ring, crater(p, vec2(0.34, -0.22), 0.11, 5.3, shake));
	vec3 color = vec3(0.8, 0.79, 0.71) * (1.0 - grey - 0.36 * ring + grain * 0.04)
			* (1.0 - 0.2 * smoothstep(0.82, 0.99, far));
	float disc = 1.0 - smoothstep(0.988, 1.0, far);
	float halo = 0.22 * pow(1.0 - smoothstep(1.0, 1.24, length(p)), 2.0);
	// Someone sits up there, on its upper left.
	float sitter = step(0.5, speck) * (1.0 - smoothstep(0.13, 0.17, length(p - vec2(-0.6, -0.86))));
	ALBEDO = mix(mix(vec3(0.45, 0.52, 0.68), color, disc) * white, vec3(0.03, 0.035, 0.06), sitter);
	ALPHA = max(max(disc, halo), sitter) * amount;
}
"""

## The widths of the line and the curls in the mountain's drawing, and the finer
## ones used here.
const FINER: Array = [["0.035, 0.065", "0.012, 0.03"], ["0.07, 0.14", "0.025, 0.07"]]

## A rolled cloud of the mountain's drawing, here in night blue with a pale line
## so that it stands off the sky.
const CLOUD_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform int shape = 0;
uniform float mirrored = 1.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
//CLOUDS
void fragment() {
	vec2 c = cloud(noise, (UV - 0.5) * vec2(5.6, -2.8), vec2(-0.1 * mirrored, -0.2), mirrored, shape);
	ALBEDO = mix(vec3(0.045, 0.065, 0.14), vec3(0.3, 0.36, 0.5), c.y);
	ALPHA = c.x * 0.94;
}
"""
