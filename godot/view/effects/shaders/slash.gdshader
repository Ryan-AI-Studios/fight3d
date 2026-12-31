// A tapered cut of light: a glint, a counter cross or a speed line. It snaps to
// full length in the first fifth of its life and then thins to nothing.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

#include "res://view/effects/shaders/common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform vec2 size = vec2(2.0, 0.2);
uniform float turn = 0.0;
uniform float age = 0.0;
// Meters pulled toward the camera; negative puts a layer behind the fighter.
uniform float lift = 0.55;
uniform float seed = 1.0;
uniform float power = 1.0;
uniform float bend = 0.0;
uniform float ink = 0.0;
// A strong blow: it arrives whole and then only fades, so that it counts as one
// flash. Every other contact opens as it always has.
uniform bool once = false;

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, size, turn, lift);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float grow = 1.0 - pow(1.0 - clamp(age * 5.0, 0.0, 1.0), 3.0);
	float head = mix(-1.0, 1.0, grow);
	float tail = mix(-1.0, once ? -0.4 : 0.85, smoothstep(0.25, 1.0, age));
	float along = clamp((p.x - tail) / max(head - tail, 0.001), 0.0, 1.0);
	float inside = step(tail, p.x) * step(p.x, head);
	float profile = pow(max(sin(along * 3.14159), 0.0), 1.7) * (1.0 - age * age);
	float y = p.y - bend * (1.0 - p.x * p.x) + bend * 0.5;
	float d = abs(y) / max(profile, 0.001);
	float soft = max(fwidth(d), 0.02);
	inside *= smoothstep(0.02, 0.1, profile);
	float body = (1.0 - smoothstep(0.35, 0.95 + soft, d)) * inside;
	float core = (1.0 - smoothstep(0.1, 0.42 + soft, d)) * inside;
	// Faint smoke beside it in place of a dark line.
	float edge = exp(-d * d * 0.8) * inside * ink * 0.4;
	vec4 out_color = vec4(0.0);
	out_color = paint(out_color, vec3(0.004, 0.003, 0.012), edge);
	out_color = paint(out_color, color.rgb * (1.0 + 1.2 * power), body);
	out_color = paint(out_color, mix(color.rgb, vec3(1.0), clamp(power * 2.0, 0.0, 1.0)) * (1.0 + 0.9 * power), core);
	out_color = light_add(out_color, color.rgb * power, exp(-d * 2.4) * inside * 0.14 * (1.0 - age));
	out_color *= open_mask(VERTEX, VIEW_MATRIX);
	ALBEDO = out_color.rgb;
	ALPHA = clamp(out_color.a, 0.0, 1.0);
}
