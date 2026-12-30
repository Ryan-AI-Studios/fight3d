// A burst of streaks. Every quad is moved here from its own random numbers, so
// a burst costs the processor nothing. CUSTOM0: angle, speed, size, lag.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform float age = 0.0;
uniform float life = 0.4;
uniform float reach = 1.0;
// Screen angle the burst leans toward and how wide it opens (1 is all round).
uniform float aim = 0.0;
uniform float spread = 1.0;
uniform float weight = 1.0;
uniform float gravity = 1.0;
uniform float thickness = 0.016;
// Which sizes this hit throws: below 1 leaves the biggest out.
uniform float fraction = 1.0;
// How many of them the quality setting draws, picked without regard to size.
uniform float share = 1.0;
uniform float power = 1.0;
// 1 draws round motes and flecks instead of streaks.
uniform float motes = 0.0;
// A strong blow: it arrives whole and then only fades, so that it counts as one
// flash. Every other contact opens as it always has.
uniform bool once = false;
// 1 makes each go out at its own time, one by one.
uniform float embers = 0.0;

varying float fade_v;
varying float hot_v;

void vertex() {
	// Once: all leave together, are out in a few ticks and then only fade.
	float lag = once ? 0.0 : CUSTOM0.w;
	float t = clamp((age - lag * 0.12) / (1.0 - lag * 0.12), 0.0, 1.0);
	float speed = mix(0.25, 1.0, CUSTOM0.y * CUSTOM0.y);
	float a = aim + (CUSTOM0.x - 0.5) * PI2 * spread;
	float hard = once ? 7.0 : 3.0;
	float drag = 1.0 - pow(1.0 - t, hard);
	float before = 1.0 - pow(1.0 - max(t - mix(0.26, 0.1, t), 0.0), hard);
	float fall = gravity * t * t * life * (once ? 0.35 : 1.0);
	vec2 dir = vec2(cos(a), sin(a));
	vec2 head = dir * (0.08 + drag * speed * reach) - vec2(0.0, fall * 1.6);
	vec2 tail = dir * (0.08 + before * speed * reach) - vec2(0.0, fall * 0.9);
	vec2 along = head - tail;
	float len = length(along);
	vec2 u = len > 0.0001 ? along / len : dir;
	float wide = thickness * weight * (0.45 + CUSTOM0.z) * (1.0 - smoothstep(0.55, 1.0, t));
	// A slowing spark thins away instead of turning into a little square.
	wide *= mix(clamp(len / max(wide * 7.0, 0.0001), 0.3, 1.0), 1.0, motes);
	len = mix(max(len, wide * 2.5), wide * 3.0, motes);
	if (embers > 0.0) {
		// Four sizes, each a little drawn out along its way.
		wide = thickness * (0.5 + 0.4 * floor(hash(CUSTOM0.w * 57.0) * 4.0)) * (1.0 - 0.4 * t);
		len = wide * 3.2;
	}
	vec2 centre = mix((head + tail) * 0.5, head, motes);
	vec2 offset = centre + u * VERTEX.x * len + vec2(-u.y, u.x) * VERTEX.y * wide * mix(2.0, 3.0, motes);
	float pick = hash(CUSTOM0.x * 91.7 + CUSTOM0.w * 43.1);
	fade_v = (CUSTOM0.z < fraction && pick < share && age >= lag * 0.12 && age < 1.0)
			? 1.0 - smoothstep(once ? 0.1 : 0.6, once ? 0.9 : 1.0, t) : 0.0;
	if (embers > 0.0) {
		float out_at = 0.35 + 0.65 * CUSTOM0.w;
		fade_v = (CUSTOM0.z < fraction && pick < share && age < out_at) ? 1.0 - smoothstep(out_at - 0.12, out_at, age) : 0.0;
	}
	if (fade_v <= 0.0) {
		offset = vec2(0.0);
	}
	hot_v = (1.0 - smoothstep(0.0, 0.55, t)) * step(0.7, CUSTOM0.z + CUSTOM0.y * 0.4) * (1.0 - embers);
	vec3 centre_view = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	centre_view -= centre_view / max(length(centre_view), 0.001) * 0.4;
	VERTEX = centre_view + vec3(offset, (CUSTOM0.y - 0.5) * 0.3);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float diamond = abs(p.x) + abs(p.y);
	float round_dot = length(p);
	float d = mix(diamond, round_dot, max(motes, embers));
	float body = 1.0 - smoothstep(1.0 - max(fwidth(d), 0.001) * 1.5, 1.0, d);
	float core = 1.0 - smoothstep(0.25, 0.6, mix(abs(p.y) * 1.4 + abs(p.x) * 0.3, round_dot * 1.4, motes));
	vec3 c = mix(color.rgb * (1.2 + power), vec3(1.0) * (1.2 + 1.0 * power), core * hot_v * step(0.01, power));
	// The color is scaled by the same amount as what it covers.
	float alpha = body * fade_v * open_mask(VERTEX, VIEW_MATRIX) * 0.85;
	ALBEDO = c * alpha;
	ALPHA = alpha;
}
