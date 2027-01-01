// Energy gathering in an open hand: mist that licks outward from the palm in the
// fighter's color, pale at its heart, with no edge anywhere.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
// Meters across the quad.
uniform float size = 0.6;
uniform float clock = 0.0;
// 0 to 1, how far the charge has come.
uniform float part = 1.0;
uniform float power = 1.0;

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, vec2(size), 0.0, 0.05);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float around = atan(p.y, p.x) / PI2;
	// Read farther out as time goes, so that the licks run outward.
	float wide = texture(noise, vec2(around * 3.0, r * 0.5 - clock * 1.6)).r - 0.5;
	float fine = texture(noise, vec2(around * 7.0 + 0.37, r * 0.9 - clock * 2.7)).g - 0.5;
	float lick = wide * 2.4 + fine * 1.3;
	// Tongues of very uneven length, longest upward.
	float reach = clamp(0.5 + lick * 0.8 + max(p.y * -1.0, 0.0) * 0.25, 0.15, 0.9);
	float body = 1.0 - smoothstep(reach * 0.3, reach + 0.1, r);
	float heart = exp(-r * r * 30.0);
	float rim = 1.0 - smoothstep(0.75, 1.0, r);
	float amount = (0.45 + 0.4 * part) * body * rim;
	vec4 out_color = paint(vec4(0.0), color.rgb * (1.1 + 0.6 * power), amount);
	out_color = paint(out_color, mix(color.rgb, vec3(1.0), 0.7) * (1.0 + 0.3 * power * part), heart * (0.45 + 0.45 * part));
	out_color = light_add(out_color, color.rgb * power, exp(-r * r * 5.0) * 0.25 * rim * part);
	ALBEDO = out_color.rgb;
	ALPHA = clamp(out_color.a, 0.0, 1.0);
}
