// A ball of energy: white-hot middle, a turning colored shell and licks that
// trail away from where it is going. Used for projectiles, muzzles and charge.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform vec2 size = vec2(1.0);
uniform float turn = 0.0;
uniform float clock = 0.0;
uniform float strength = 1.0;
uniform float seed = 1.0;
uniform float power = 1.0;
uniform int style = 0;
// How far the licks stream behind, 0 for a round charging ball.
uniform float stream = 0.0;
// 1 draws streaks falling inward, for a charge.
uniform float gather = 0.0;

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, size, turn, 0.2);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	// x is the way of travel; the far side of the ball stretches into a tail.
	// A round head riding toward the front of the quad, its tail drawn out behind.
	vec2 q = p - vec2(0.45 * stream, 0.0);
	float back = clamp(-q.x, 0.0, 1.0);
	if (q.x < 0.0) {
		q.x /= 1.0 + stream * 2.4;
	}
	q.y *= 1.0 + stream * 1.3 * back;
	q *= 1.0 + stream * 0.25;
	float r = length(q);
	float angle = atan(q.y, q.x);
	float behind = back * stream;
	vec4 n = texture(noise, vec2(angle / PI2 * 2.0 + seed + clock * 0.3, r * 0.9 - clock * 1.7));
	vec4 flow = texture(noise, vec2(p.x * 0.6 + clock * 2.1, p.y * 1.7 + seed));
	float lick = (n.r - 0.5) * 0.45 + (flow.g - 0.5) * behind * 0.9;
	// The head stays crisp; the tail is what frays.
	float radius = 0.34 + lick * mix(1.0, 0.25 + back, stream);
	float soft = max(fwidth(r), 0.004);
	vec4 out_color = vec4(0.0);
	float shell = 1.0 - smoothstep(radius - soft, radius + soft, r);
	if (style == 0) {
		out_color = paint(out_color, vec3(0.004, 0.006, 0.025),
				(1.0 - smoothstep(radius + 0.04 - soft, radius + 0.04 + soft, r)) * 0.9);
		out_color = paint(out_color, color.rgb * (0.85 + 0.6 * power), shell);
		float swirl = step(0.6, texture(noise, vec2(angle / PI2 + r * 1.5 - clock * 1.3, r)).g);
		out_color = paint(out_color, mix(color.rgb, vec3(1.0), 0.5) * (0.9 + 0.5 * power), swirl * shell);
	} else if (style == 1) {
		float arm = sin(angle * 3.0 + r * 11.0 - clock * 14.0 + n.r * 3.0);
		out_color = paint(out_color, color.rgb * mix(0.25, 1.2, smoothstep(-0.2, 0.6, arm)), shell * 0.92);
		out_color = light_add(out_color, color.rgb * power * 1.4, shell * smoothstep(0.55, 1.0, arm));
	} else {
		float crack = step(0.62, texture(noise, vec2(angle / PI2 * 4.0 + floor(clock * 14.0) * 0.37, r * 0.5)).b);
		out_color = paint(out_color, vec3(0.004, 0.002, 0.008),
				1.0 - smoothstep(radius + 0.1 - soft, radius + 0.1 + soft, r - crack * 0.12));
		out_color = paint(out_color, color.rgb * (0.9 + power), shell * (0.4 + 0.6 * crack));
	}
	float core = 1.0 - smoothstep(0.19 - soft, 0.19 + soft, r - (n.r - 0.5) * 0.12);
	out_color = paint(out_color, vec3(1.0) * (1.15 + 0.6 * power), core);
	out_color = light_add(out_color, color.rgb * power, exp(-max(r - radius, 0.0) * 6.0) * 0.28 * (1.0 - shell)
			* (1.0 - smoothstep(0.7, 1.0, length(p))));
	if (gather > 0.0) {
		float a = atan(p.y, p.x) / PI2 * 26.0;
		float id = floor(a);
		float phase = fract(clock * (1.6 + hash(id) * 1.8) + hash(id + 3.0));
		float at = 1.0 - phase;
		// Needles: thick at the leading end, thinning out behind.
		float behind_head = clamp((length(p) - at) / 0.34, 0.0, 1.0);
		float half_width = 0.13 * (1.0 - behind_head) * step(0.4, hash(id + 9.0));
		float line = (1.0 - smoothstep(half_width * 0.5, max(half_width, 0.001), abs(fract(a) - 0.5))) * step(at, length(p))
				* step(0.001, half_width) * step(behind_head, 0.999) * step(0.28, length(p)) * (1.0 - smoothstep(0.8, 1.0, length(p)));
		out_color = light_add(out_color, mix(color.rgb, vec3(1.0), 0.35) * (1.4 + power), line * gather);
	}
	float edge = 1.0 - smoothstep(0.92, 1.0, max(abs(p.x), abs(p.y)));
	ALBEDO = out_color.rgb * strength * edge;
	ALPHA = clamp(out_color.a * strength * edge, 0.0, 1.0);
}
