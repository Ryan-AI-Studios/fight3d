// A soft burst of pale dust knocked out of the clothes: two or three clumps that
// open fast, slow and dissolve from the edges. Each is lit on the side toward
// the burst and shaded away from it, from a normal worked out of the noise.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.62, 0.57, 0.5, 1.0);
// The burst's color, which lights the dust while it is young.
uniform vec4 glow : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform vec2 size = vec2(1.0);
uniform float age = 0.0;
uniform float lift = 0.1;
uniform float seed = 1.0;
// The way on screen the blow drives.
uniform vec2 away = vec2(1.0, 0.0);
uniform float lit = 0.0;
uniform int clumps = 3;
// Meters it goes on away from the blow over its life.
uniform float drift = 0.0;
// 1 lays the clumps out in a row along the way of the blow, each drawn long.
uniform float stretch = 0.0;

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, size, 0.0, lift);
	MODELVIEW_MATRIX[3].xy += away * drift * (1.0 - pow(1.0 - age, 2.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float grow = 1.0 - pow(1.0 - clamp(age, 0.0, 1.0), 3.0);
	vec2 side = vec2(-away.y, away.x);
	float cover = 0.0;
	float shade = 0.0;
	vec2 rough_at = p * 0.9 + vec2(seed, -age * 0.35);
	float rough = texture(noise, rough_at).r - 0.5;
	float fine = texture(noise, rough_at * 2.7).r - 0.5;
	vec2 slope = vec2(texture(noise, rough_at + vec2(0.04, 0.0)).r, texture(noise, rough_at + vec2(0.0, -0.04)).r)
			- texture(noise, rough_at).r;
	for (int i = 0; i < clumps; i++) {
		float id = float(i) * 7.7 + seed;
		float spread = float(i) - float(clumps - 1) * 0.5;
		float radius = (0.22 + 0.16 * hash(id)) * mix(0.55, 1.15, grow);
		vec2 centre = away * (0.04 + (0.22 + 0.26 * hash(id + 1.0)) * grow)
				+ side * spread * (0.12 + 0.24 * grow) - vec2(0.0, 0.06 * age * age);
		vec2 rel = (p - centre) / radius;
		if (stretch > 0.5) {
			float t = float(i) / float(max(clumps - 1, 1));
			radius = (0.17 + 0.09 * hash(id)) * mix(0.55, 1.1, grow);
			centre = away * (-0.08 + t * 0.7 * mix(0.45, 1.0, grow)) + side * (hash(id + 3.0) - 0.5) * 0.2
					- vec2(0.0, 0.05 * age * age);
			vec2 off = p - centre;
			rel = vec2(dot(off, away) / 1.35, dot(off, side)) / radius;
		}
		float d = length(rel) + rough * mix(0.8, 1.35, stretch) + fine * mix(0.22, 0.5, stretch);
		// Gone from the edges inward.
		float edge = mix(1.1, 0.25, smoothstep(0.25, 1.0, age));
		float here = 1.0 - smoothstep(edge - 0.65, edge + 0.05, d);
		if (here > 0.001) {
			vec3 normal = normalize(vec3(rel * 0.75 - slope * 1.6, sqrt(max(1.0 - dot(rel, rel) * 0.55, 0.05))));
			float light = dot(normal, normalize(vec3(-away * 0.8 + vec2(0.0, 0.45), 0.55))) * 0.5 + 0.5;
			shade = mix(shade, light, here);
			cover = cover + here * (1.0 - cover);
		}
	}
	// Hard-edged enough to read as clumps, soft enough never to be a cartoon cloud.
	vec3 body = color.rgb * mix(0.36, 0.98, smoothstep(0.2, 0.85, shade));
	body += glow.rgb * lit * smoothstep(0.45, 0.9, shade) * (1.0 - smoothstep(0.0, 0.45, age));
	// Eaten away in holes by a rising threshold, not faded.
	float eat = smoothstep(0.4, 1.0, age) * 1.1 - 0.1;
	cover *= smoothstep(eat - 0.07, eat + 0.07, texture(noise, rough_at * 1.6).b * 0.45 + rough + 0.5);
	float alpha = cover * 0.93
			* (1.0 - smoothstep(0.82, 1.0, max(abs(p.x), abs(p.y))));
	alpha *= above_floor(VERTEX, INV_VIEW_MATRIX);
	ALBEDO = body * alpha;
	ALPHA = alpha;
}
