// The one opening of light at an Ultimate's click: a glow with still rays, and a
// thin ring leaving it. Nothing in it twinkles: only the level changes its light.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform float size = 3.8;
uniform float level = 0.0;
// How far out the ring has got, 0 to 1.
uniform float ring = 0.0;

void vertex() {
	mat4 face = mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = (length(p) > 0.0001 ? atan(p.y, p.x) : 0.0);
	float left = max(1.0 - r, 0.0);
	float glow = pow(left, 3.4);
	float rays = pow(abs(cos(angle * 4.0 + 0.3)), 40.0) * left
			+ pow(abs(cos(angle * 1.5 + 1.1)), 90.0) * left * 1.4;
	float edge = (1.0 - smoothstep(0.0, 0.05, abs(r - ring))) * 0.35 * step(0.001, ring) * left;
	float lit = clamp(glow * 1.1 + rays * 0.8 + edge, 0.0, 1.0) * level;
	ALBEDO = mix(color.rgb, vec3(1.0), clamp(glow * 1.5, 0.0, 1.0)) * lit;
	ALPHA = lit * 0.85;
}
