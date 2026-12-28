// The light a beam throws on the floor under its whole length. It only adds a
// soft color that stays well below the glow threshold: the floor never glows.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "common.gdshaderinc"

const float REACH = 1.5;

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform vec3 from_point;
uniform vec3 to_point = vec3(1.0, 0.0, 0.0);
uniform float clock = 0.0;
uniform float strength = 1.0;

varying vec2 place;

void vertex() {
	vec3 a = vec3(from_point.x, 0.015, from_point.z);
	vec3 b = vec3(to_point.x, 0.015, to_point.z);
	float len = max(length(b - a), 0.001);
	vec3 dir = (b - a) / len;
	vec3 side = vec3(-dir.z, 0.0, dir.x);
	// The strip runs a little past both ends, so the pool of light is round.
	float x = mix(-REACH, len + REACH, UV.x);
	float y = (UV.y - 0.5) * 2.0 * REACH;
	place = vec2(x, y);
	VERTEX = (VIEW_MATRIX * vec4(a + dir * x + side * y, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float len = length(vec2(to_point.x - from_point.x, to_point.z - from_point.z));
	float past = place.x - clamp(place.x, 0.0, len);
	float d = length(vec2(past, place.y)) / REACH;
	float ripple = 0.8 + 0.4 * texture(noise, vec2(place.x * 0.2 - clock * 2.4, 0.3)).r;
	float pool = pow(max(1.0 - d, 0.0), 2.0) * ripple;
	ALBEDO = color.rgb * pool * strength * 0.42;
	ALPHA = 0.0;
}
