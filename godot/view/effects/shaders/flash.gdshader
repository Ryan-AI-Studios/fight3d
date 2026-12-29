// The impact shape. One hard first frame, then it breaks apart and thins.
// shape: 0 anime (cut spikes), 1 donghua (ink splash), 2 manhwa (torn ink).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

#include "res://view/effects/shaders/common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform vec2 size = vec2(1.0);
uniform float turn = 0.0;
uniform float age = 0.0;
// Meters pulled toward the camera; negative puts a layer behind the fighter.
uniform float lift = 0.45;
uniform float seed = 1.0;
uniform float power = 1.0;
// 0 keeps the middle in the signature color, for reduced flash.
uniform float white = 1.0;
uniform int shape = 0;
// A strong blow: it arrives whole and then only fades, so that it counts as one
// flash. Every other contact opens as it always has.
uniform bool once = false;
// Times the white-hot heart's size, and the age at which all begins to fade.
uniform float heart = 1.0;
uniform float hold = 0.45;

// The longest spikes reach past `size`; the square is that much bigger, so
// none is cut straight at its edge. The shape itself stays as big.
float margin() {
	return shape == 0 ? 1.12 : 1.66;
}

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, size * margin(), turn, lift);
}

// Uneven spikes round the circle; a few are far longer than the rest.
float spikes(float angle, float count, float salt) {
	float a = angle / PI2 * count;
	float cell = floor(a);
	float along = abs(fract(a) - 0.5) * 2.0;
	float id = mod(cell, count) + salt;
	float reach = 0.25 + 0.75 * pow(hash(id), 2.2);
	float width = 0.35 + 0.5 * hash(id + 7.0);
	return reach * pow(clamp(1.0 - along / width, 0.0, 1.0), 1.7);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * margin();
	float r = length(p);
	float angle = atan(p.y, p.x);
	float open = 1.0 - pow(1.0 - clamp(age * 3.2, 0.0, 1.0), 3.0);
	float fade = 1.0 - smoothstep(once ? hold : 0.45, 1.0, age);
	// The middle empties as it ages, so the shape reads as a burst, not a disc.
	float hollow = smoothstep(0.12, 0.85, age) * 0.75;
	vec4 n = texture(noise, vec2(angle / PI2 * 2.0 + seed, r * 0.7 - (once ? 0.0 : age * 0.35)));
	vec4 n2 = texture(noise, p * 0.55 + vec2(seed, age * 0.2));
	float radius = 0.0;
	if (shape == 0) {
		float long_axis = pow(clamp(1.0 - abs(sin(angle)) * 5.0, 0.0, 1.0), 2.0) * 0.82;
		radius = 0.17 + max(spikes(angle, 11.0, seed) * 0.62, spikes(angle + 0.31, 5.0, seed + 3.0) * 0.86);
		radius = max(radius, long_axis + 0.12);
	} else if (shape == 1) {
		// Brush strokes flung round in a spiral, fat at the root and curling out.
		float curl = angle + r * 2.3 - (once ? 0.0 : age * 1.6) + (n2.r - 0.5) * 0.2;
		float arm = pow(max(0.5 + 0.5 * sin(curl * 5.0 + seed), 0.0), 2.2);
		// Five arms round the circle: the index wraps where atan() jumps. The
		// window keeps the numbers of the arms away from that jump.
		float lowest = floor(seed / PI2 + 0.25) - 2.0;
		float arm_id = mod(floor((curl * 5.0 + seed) / PI2 + 0.25) - lowest, 5.0) + lowest;
		float reach = 0.55 + 0.45 * hash(arm_id + seed);
		radius = 0.24 + arm * reach * 0.62 + spikes(curl + 0.5, 13.0, seed + 2.0) * 0.3 + (n.r - 0.5) * 0.1;
	} else {
		radius = 0.24 + spikes(angle, 17.0, seed) * 0.6 + spikes(angle + 0.2, 6.0, seed + 5.0) * 0.55
				+ (n.g - 0.5) * 0.28;
	}
	if (once) {
		radius *= mix(0.92, 1.0, open) * mix(1.0, 0.85, smoothstep(hold, 1.0, age));
	} else {
		radius *= mix(0.45, 1.0, open) * (shape == 1 ? 1.0 + 0.3 * smoothstep(0.25, 1.0, age)
				: mix(1.0, 0.82, smoothstep(0.55, 1.0, age)));
	}
	float d = r - radius;
	float soft = max(fwidth(r), 0.002) * 1.2;
	float body = 1.0 - smoothstep(-soft, soft, d);
	float inner = smoothstep(hollow - 0.05, hollow + 0.05, r + (n2.g - 0.5) * 0.45);
	float whole = body;
	float opened = mix(1.0, inner, step(0.12, age));
	body *= opened;
	float core_r = min(radius * 0.62, 0.27 + (radius - 0.27) * 0.22) * heart
			* mix(1.0, 0.0, once ? smoothstep(hold * 0.3, hold + 0.1, age) : smoothstep(0.05, 0.55, age));
	// Gone with its radius, or half of it would stay as a dot in the middle.
	float core = (1.0 - smoothstep(-soft, soft, r - core_r)) * smoothstep(0.0, soft, core_r);
	vec4 out_color = vec4(0.0);
	float heat = power * mix(1.0, 0.45, smoothstep(0.0, 0.5, age));
	if (shape == 0) {
		float ink = 1.0 - smoothstep(-soft, soft, d - 0.035 - 0.02 * (1.0 - r));
		out_color = paint(out_color, vec3(0.005, 0.006, 0.02), // Ink round the outside only, so the emptied middle stays clear.
				clamp(ink - whole, 0.0, 1.0) * opened * fade * (1.0 - smoothstep(0.3, 0.6, age)));
		out_color = paint(out_color, color.rgb * (1.0 + 1.1 * heat), body * fade);
		float band = 1.0 - smoothstep(-soft, soft, r - core_r * 1.45);
		out_color = paint(out_color, mix(color.rgb, vec3(1.0), 0.55 * white) * 1.6 * heat, band * body * fade);
	} else if (shape == 1) {
		float dry = smoothstep(0.25, 0.5, n.g + (0.55 - age) * 0.55);
		float ink = 1.0 - smoothstep(-soft, soft, d - 0.05 * n2.g);
		out_color = paint(out_color, color.rgb * 0.07, ink * fade * dry * 0.92);
		float wash = 1.0 - smoothstep(-soft, soft, d + 0.05 + (n.r - 0.5) * 0.08);
		out_color = paint(out_color, color.rgb * (0.55 + 0.6 * heat), wash * fade * dry);
		float silk = 1.0 - smoothstep(-soft, soft, d + 0.17);
		out_color = paint(out_color, mix(color.rgb, vec3(0.95, 1.0, 0.82), 0.45) * (1.0 + 0.7 * heat), silk * fade * dry);
	} else {
		float ink = 1.0 - smoothstep(-soft, soft, d - 0.075 * (0.4 + n.b));
		out_color = paint(out_color, vec3(0.004, 0.002, 0.008), ink * fade * opened);
		float fill = 1.0 - smoothstep(-soft, soft, d + 0.035);
		out_color = paint(out_color, color.rgb * (0.9 + heat), fill * fade * smoothstep(0.3, 0.5, n2.g + 0.2));
	}
	out_color = paint(out_color, mix(color.rgb * 1.3, vec3(1.0) * (0.95 + 1.1 * heat), white), core * fade);
	out_color *= open_mask(VERTEX, VIEW_MATRIX);
	ALBEDO = out_color.rgb;
	ALPHA = clamp(out_color.a, 0.0, 1.0);
}
