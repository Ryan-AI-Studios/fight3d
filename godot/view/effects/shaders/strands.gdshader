// Fine curved sparks in a few jets. Every strand is a strip of the streak mesh,
// laid along its own path from the age, so a burst costs the processor nothing.
// CUSTOM0: angle, speed, width, trail length. VERTEX.x: 0 tail, 1 head.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://view/effects/shaders/common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform float age = 0.0;
uniform float life = 0.25;
uniform float reach = 1.5;
// Screen angle of the middle jet and how much of the circle they open over.
uniform float aim = 0.0;
uniform float spread = 0.22;
uniform float jets = 4.0;
uniform float curve = 0.3;
uniform float gravity = 1.0;
// Full width in meters.
uniform float thickness = 0.011;
uniform float share = 1.0;
uniform float power = 1.0;
// 0 keeps the heads in the fighter's color, for reduced flash.
uniform float white = 1.0;
// Meters toward the camera; negative puts them behind the one struck.
uniform float lift = 0.3;

varying float along;
varying float side;

vec2 path(float time, vec2 dir, float speed, float bend) {
	float drag = 1.0 - pow(1.0 - clamp(time, 0.0, 1.0), 4.0);
	float seconds = max(time, 0.0) * life;
	return dir * (0.08 + drag * speed * reach) + vec2(-dir.y, dir.x) * bend * drag * drag * speed * reach
			- vec2(0.0, gravity * 4.9 * seconds * seconds);
}

void vertex() {
	float jet = floor(CUSTOM0.x * jets);
	float a = aim + ((jet + 0.5) / jets - 0.5 + (hash(jet + 3.0) - 0.5) * 0.7 / jets
			+ (hash(CUSTOM0.x * 57.0) - 0.5) * 0.5 / jets) * PI2 * spread;
	vec2 dir = vec2(cos(a), sin(a));
	float speed = (0.3 + 0.7 * CUSTOM0.y) * (0.55 + 0.45 * hash(jet + 23.0));
	float bend = curve * (hash(jet + 11.0) - 0.5 + (hash(CUSTOM0.y * 31.0) - 0.5) * 0.4);
	float head = clamp((age - CUSTOM0.z * 0.12) * 1.1, 0.0, 1.0);
	// Very different lengths: most are short, a few trail far.
	float span = 0.04 + 0.4 * CUSTOM0.w * CUSTOM0.w;
	float time = head - span * (1.0 - VERTEX.x);
	vec2 at = path(time, dir, speed, bend);
	vec2 tangent = path(time + 0.02, dir, speed, bend) - path(time - 0.02, dir, speed, bend);
	tangent = length(tangent) > 0.0001 ? normalize(tangent) : dir;
	// Fine at the tail, and gone at the end by getting thinner.
	float wide = thickness * (0.6 + 0.8 * CUSTOM0.z) * (0.15 + 0.85 * VERTEX.x)
			* (1.0 - smoothstep(0.55, 1.0, head));
	if (CUSTOM0.z >= share || head <= 0.0 || age >= 1.0) {
		wide = 0.0;
		at = vec2(0.0);
	}
	along = VERTEX.x;
	side = VERTEX.y;
	vec3 centre = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	centre -= centre / max(length(centre), 0.001) * lift;
	VERTEX = centre + vec3(at + vec2(-tangent.y, tangent.x) * side * wide, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float alpha = 1.0 - smoothstep(0.55, 1.0, abs(side) * 2.0);
	// White only at the head; the tail is the fighter's own color.
	vec3 own = color.rgb * (1.8 + power);
	vec3 hot = mix(own, vec3(1.0) * (1.3 + power), white);
	ALBEDO = mix(own, hot, smoothstep(0.72, 0.97, along)) * alpha;
	ALPHA = alpha;
}
