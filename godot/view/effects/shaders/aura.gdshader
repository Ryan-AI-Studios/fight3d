// The aura stands behind the fighter and stays clear in the middle, so the body
// and the start of an attack are never covered.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform vec2 size = vec2(1.8, 2.6);
uniform float clock = 0.0;
uniform float strength = 1.0;
uniform float power = 1.0;
uniform int style = 0;

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, size, 0.0, -0.2);
}

void fragment() {
	// x across -1..1, h from the feet (0) to the top (1).
	float x = UV.x * 2.0 - 1.0;
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	vec4 n = texture(noise, vec2(x * 0.75, h * 0.55 - clock * 0.9));
	vec4 n2 = texture(noise, vec2(x * 1.6 + 0.4, h * 1.1 - clock * 1.7));
	float waist = 0.6 * sqrt(clamp(1.0 - pow(h, 3.0), 0.0, 1.0)) * smoothstep(-0.45, 0.25, h) + 0.04;
	float tongue = (n.r - 0.5) * 0.62 * (0.35 + h) + (n2.r - 0.5) * 0.3 * (0.2 + h);
	float d = abs(x + (n.g - 0.5) * 0.18 * h) - waist - tongue;
	if (style == 0) {
		// Big clean tongues of flame that climb, offset left and right, with a
		// crown of points on top. Smooth edges: flame, not lightning.
		float side_of = step(0.0, x);
		float climb = h * 2.8 - clock * 2.6 + side_of * 0.5 + sin(h * 5.0 + side_of * 2.0) * 0.12;
		float tooth = pow(fract(climb), 2.6) * (1.0 - smoothstep(0.93, 1.0, fract(climb)));
		d = abs(x) - waist * (0.74 + tooth * 0.62) - sin(h * 11.0 - clock * 9.0 + side_of * 3.0) * 0.025;
		float spire = 1.0 - abs(fract(x * 2.1 + 0.5 + sin(clock * 5.0) * 0.06) - 0.5) * 2.0;
		d = max(d, (h - 0.6 - pow(spire, 2.0) * 0.34) * 1.2);
	}
	float soft = max(fwidth(d), 0.006);
	float inside = 1.0 - smoothstep(-soft, soft, d);
	// Strong at the rim, nearly empty over the body.
	float rim = smoothstep(-0.3, -0.02, d);
	float top_fade = 1.0 - smoothstep(0.75, 1.0, h);
	vec4 out_color = vec4(0.0);
	if (style == 0) {
		// Flat cel flame: a faint body, a solid band and a thin hot edge low down.
		float back = 1.0 - smoothstep(-soft, soft, d - 0.09 - 0.07 * sin(h * 13.0 - clock * 11.0));
		out_color = paint(out_color, color.rgb * 0.35, back * (1.0 - inside) * 0.6);
		out_color = paint(out_color, color.rgb * 0.8, inside * smoothstep(-0.32, -0.02, d) * 0.6);
		out_color = paint(out_color, color.rgb * (0.9 + 0.7 * power), step(-0.075, d) * inside * 0.95);
		float hot = step(-0.022, d) * inside * (1.0 - smoothstep(0.25, 0.7, h));
		out_color = paint(out_color, mix(color.rgb, vec3(1.0), 0.6) * (1.0 + 0.5 * power), hot);
		// Speed lines rising inside the flame's edge.
		float lines = texture(noise, vec2(h * 0.3 - clock * 1.5, x * 1.9)).g;
		out_color = paint(out_color, color.rgb * (0.9 + 0.5 * power),
				step(0.66, lines) * inside * smoothstep(-0.34, -0.12, d) * 0.75);
	} else if (style == 1) {
		for (int k = 0; k < 3; k++) {
			float f = float(k);
			float wave = sin(h * 7.0 - clock * (4.0 + f) + f * 2.1) * (0.5 - h * 0.25) + (n.r - 0.5) * 0.25;
			float thick = 0.045 * (1.0 - h) + 0.008;
			float ribbon = 1.0 - smoothstep(thick - soft, thick + soft, abs(x - wave));
			float behind = smoothstep(0.1, 0.34, abs(x)) * 0.75 + 0.25;
			out_color = paint(out_color, color.rgb * (1.0 + power), ribbon * behind * 0.9);
			out_color = light_add(out_color, color.rgb * power, exp(-abs(x - wave) * 22.0) * 0.15 * behind);
		}
		out_color = paint(out_color, color.rgb * 0.35, inside * rim * smoothstep(0.35, 0.65, n2.g) * 0.55);
	} else {
		float ink = 1.0 - smoothstep(-soft, soft, d - 0.09 * (0.3 + n2.b));
		out_color = paint(out_color, vec3(0.005, 0.002, 0.012), ink * smoothstep(-0.3, -0.02, d) * 0.85);
		out_color = paint(out_color, color.rgb * (0.9 + power), inside * step(-0.085, d));
		out_color = paint(out_color, color.rgb * 0.5, inside * rim * step(0.56, n.g) * 0.7);
	}
	out_color = light_add(out_color, color.rgb * power, exp(-max(d, 0.0) * 10.0) * (1.0 - inside) * 0.16);
	float side = 1.0 - smoothstep(0.85, 1.0, abs(x));
	float amount = strength * top_fade * side * smoothstep(0.0, 0.2, h);
	ALBEDO = out_color.rgb * amount;
	ALPHA = clamp(out_color.a * amount, 0.0, 1.0);
}
