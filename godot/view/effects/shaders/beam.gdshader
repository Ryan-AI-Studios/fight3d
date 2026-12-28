// The beam: a strip turned to face the camera along its own line. Across it,
// distances are counted in half hit-widths: inside 1 is the hot core, which is
// what actually hits; out to about 2.5 is a softer sheath that only looks on.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "common.gdshaderinc"

// Half-widths from the middle to the strip's edge, room for the ragged sheath.
// Wide enough for the widest sheath and rim, those of the first instant.
const float SPREAD = 5.8;

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform vec3 from_point;
uniform vec3 to_point = vec3(1.0, 0.0, 0.0);
uniform float half_width = 0.15;
uniform float clock = 0.0;
uniform float strength = 1.0;
uniform float power = 1.0;
uniform int style = 0;
// 1 on the first instant, falling to 0: a fatter sheath and a core white
// right across. The core itself keeps the true hit width.
uniform float punch = 0.0;
// 1 while the beam is live, falling to 0 as it thins away afterwards.
uniform float body_left = 1.0;
// The share of the width at the source, and how far out the soft sheath runs.
uniform float throat = 0.55;
// How far along it takes to open to the full width.
uniform float opening = 0.8;
uniform float sheath = 1.0;
// How bright everything outside the core is, so that nobody thinks it hit.
uniform float outside = 1.0;

varying float along_v;

void vertex() {
	vec3 a = (VIEW_MATRIX * vec4(from_point, 1.0)).xyz;
	vec3 b = (VIEW_MATRIX * vec4(to_point, 1.0)).xyz;
	vec3 span = b - a;
	vec3 dir = span / max(length(span), 0.001);
	// Zero when the camera looks straight down the beam, so not normalize().
	vec3 to_eye = -(a + b) * 0.5;
	vec3 across = cross(dir, to_eye / max(length(to_eye), 0.001));
	vec3 side = across / max(length(across), 0.001);
	along_v = UV.x * length(to_point - from_point);
	VERTEX = mix(a, b, UV.x) + side * (UV.y - 0.5) * 2.0 * half_width * SPREAD;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float y = (UV.y - 0.5) * 2.0 * SPREAD;
	float d = abs(y);
	float x = along_v;
	float len = length(to_point - from_point);
	// A narrow throat at the source and a rounded head.
	float shape = mix(throat, 1.0, smoothstep(0.0, opening, x)) * sqrt(clamp((len - x) / 0.5, 0.0, 1.0));
	float fat = 1.0 + 0.55 * punch;
	vec4 n = texture(noise, vec2(x * 0.16 - clock * 2.4, y * 0.09 + 0.1));
	vec4 n2 = texture(noise, vec2(x * 0.5 - clock * 4.0, y * 0.22 + 0.6));
	float soft = max(fwidth(y), 0.02);
	// Outside below 1 marks a beam whose width players judge: it is given an
	// uneven, soft edge about the true width, and wind along its middle.
	float windy = 1.0 - step(0.999, outside);
	float core_edge = shape * (1.0 + (n2.r - 0.5) * mix(0.16, 0.3, windy)) * mix(0.25, 1.0, body_left);
	float outer = shape * fat * sheath * (2.35 + (n.r - 0.5) * 1.1) * mix(0.55, 1.0, body_left);
	vec4 out_color = vec4(0.0);

	// The sheath: thin enough to see through, fading toward its edge.
	float thin = mix(0.72, 0.3, smoothstep(core_edge, max(outer, core_edge + 0.01), d));
	if (style == 0) {
		float skin = 1.0 - smoothstep(outer - 0.18, outer + 0.18, d);
		float step_in = 1.0 - smoothstep(outer * 0.68 - soft, outer * 0.68 + soft, d);
		out_color = paint(out_color, color.rgb * 0.8, skin * mix(0.34, 0.62, step_in));
	} else if (style == 1) {
		float skin = 1.0 - smoothstep(outer - 0.6, outer + 0.2, d);
		out_color = paint(out_color, color.rgb * 0.75, skin * thin * (0.55 + n2.g * 0.8));
		// Two silk strands winding round the core.
		for (int k = 0; k < 2; k++) {
			float wave = sin(x * 2.6 - clock * 20.0 + float(k) * 3.14159) * outer * 0.8;
			float strand = 1.0 - smoothstep(0.1, 0.34, abs(y - wave));
			out_color = paint(out_color, mix(color.rgb, vec3(0.9, 1.0, 0.8), 0.25) * (0.9 + 0.4 * power),
					strand * step(0.01, shape) * 0.85);
		}
	} else {
		float tooth = abs(fract(x * 0.9 - clock * 5.0 + step(0.0, y) * 0.5) - 0.5) * 2.0;
		float torn = outer * (0.72 + tooth * tooth * 0.5);
		float skin = 1.0 - smoothstep(torn - soft, torn + soft, d);
		float rim = 1.0 - smoothstep(torn + 0.2 - soft, torn + 0.2 + soft, d);
		out_color = paint(out_color, vec3(0.004, 0.002, 0.01), (rim - skin) * 0.7 * step(0.01, shape));
		out_color = paint(out_color, color.rgb * 0.7, skin * thin * step(0.28, n2.g + 0.08));
	}

	// Streaks racing down the whole length, inside the sheath.
	float run = texture(noise, vec2(x * 0.07 - clock * 3.6, y * 0.55)).g;
	float run2 = texture(noise, vec2(x * 0.11 - clock * 5.5 + 0.4, y * 0.37 + 0.3)).g;
	float streak = max(smoothstep(0.66, 0.74, run), smoothstep(0.68, 0.78, run2))
			* (1.0 - smoothstep(outer - 0.4, outer, d)) * step(0.01, shape);
	out_color = paint(out_color, mix(color.rgb, vec3(1.0), 0.3) * (0.95 + 0.35 * power), streak * 0.85);

	// The core: the signature color burning, white down its middle.
	if (style != 1) {
		float line = 1.0 - smoothstep(core_edge + 0.16 - soft, core_edge + 0.16 + soft, d);
		out_color = paint(out_color, vec3(0.004, 0.006, 0.025), line * step(0.01, shape) * 0.75);
	}
	float blur = mix(soft, max(0.2, soft), windy);
	float core = 1.0 - smoothstep(core_edge - blur, core_edge + blur, d);
	out_color = paint(out_color, color.rgb * (1.0 + 0.45 * power), core * step(0.01, shape));
	float white_edge = core_edge * mix(0.6, 1.0, punch);
	float white = 1.0 - smoothstep(white_edge - soft, white_edge + soft, d);
	out_color = paint(out_color, mix(color.rgb * 1.6, vec3(1.0) * (1.12 + (0.2 + 0.5 * punch) * power), min(power * 2.0, 1.0)),
			white * step(0.01, shape));
	// Long thin streaks, paler than the light they run through.
	float line_a = texture(noise, vec2(x * 0.035 - clock * 2.2, y * 1.6 + 0.2)).g;
	float line_b = texture(noise, vec2(x * 0.05 - clock * 3.1 + 0.5, y * 2.3 + 0.7)).g;
	float wind = max(smoothstep(0.56, 0.66, line_a), smoothstep(0.6, 0.7, line_b));
	out_color = paint(out_color, mix(color.rgb, vec3(1.0), 0.55) * 1.05,
			wind * core * windy * step(0.01, shape) * 0.7);
	out_color = light_add(out_color, color.rgb * power, exp(-max(d - core_edge, 0.0) * 1.3) * 0.07
			* shape * (1.0 - smoothstep(2.8, 3.6, d)));
	float shown = strength * mix(outside, 1.0, 1.0 - smoothstep(core_edge - soft, core_edge + 0.12, d));
	ALBEDO = out_color.rgb * shown;
	ALPHA = clamp(out_color.a * shown, 0.0, 1.0);
}
