// Low dust along the floor: five to seven flat soft clumps of uneven size on one
// standing quad. They leave from under the feet, run outward away from the blow,
// slow, and thin from the edges in. No outline and no light of their own.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.54, 0.49, 0.42, 1.0);
uniform vec2 size = vec2(1.0);
uniform float age = 0.0;
// Meters pulled toward the camera; negative puts a layer behind the fighter.
uniform float lift = -0.35;
uniform float seed = 1.0;
// Which way on screen the blow drives, -1 left to 1 right; 0 spreads both ways.
uniform float away = 0.0;
// What is already drawn, so the dust thins where it meets the floor or a body.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, size, 0.0, lift);
}

void fragment() {
	// In halves of the height, down positive: the floor is at the bottom.
	float aspect = size.x / size.y;
	vec2 q = vec2((UV.x * 2.0 - 1.0) * aspect, UV.y * 2.0 - 1.0);
	float grow = 1.0 - pow(1.0 - clamp(age, 0.0, 1.0), 3.0);
	float rough = texture(noise, q * 0.35 + vec2(seed, -age * 0.12)).r - 0.5;
	int count = 5 + int(hash(seed * 5.0) * 2.999);
	float cover = 0.0;
	for (int i = 0; i < count; i++) {
		float id = float(i) * 7.3 + seed;
		float radius = (0.29 + 0.56 * hash(id)) * mix(0.55, 1.0, grow);
		float run = (0.2 + 0.8 * hash(id + 1.0)) * aspect * 0.65 * grow;
		float way = away > 0.2 ? 1.0 : (away < -0.2 ? -1.0 : (i % 2 == 0 ? 1.0 : -1.0));
		// Driven one way, one of them still falls back the other.
		way *= i == 1 && abs(away) > 0.2 ? -0.4 : 1.0;
		// In a ring the far ones lie a little higher.
		float back = abs(away) > 0.2 ? 0.0 : hash(id + 3.0) * 0.35;
		vec2 centre = vec2(way * run + (hash(id + 2.0) - 0.5) * 0.5, 0.78 - radius * 0.55 - back);
		float d = length((q - centre) / vec2(radius * 1.8, radius * 0.95)) + rough * 0.8;
		cover = max(cover, (1.0 - smoothstep(mix(0.3, -0.2, age), mix(1.25, 0.85, age), d)) * 0.85);
	}
	float alpha = cover * 0.92 * (1.0 - smoothstep(0.5, 1.0, age)) * (1.0 - smoothstep(0.72, 1.0, UV.y * 2.0 - 1.0))
			* (1.0 - smoothstep(0.85, 1.0, abs(UV.x * 2.0 - 1.0)));
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	alpha *= clamp((VERTEX.z - behind.z / behind.w) / 0.12, 0.0, 1.0);
	alpha *= above_floor(VERTEX, INV_VIEW_MATRIX);
	ALBEDO = color.rgb * (1.0 + 0.25 * (0.5 - UV.y)) * alpha;
	ALPHA = alpha;
}
