// The bright parts of a hit. One value per pixel, heat, from 1 at the core to 0
// at the edge and falling with age, is looked up in the fighter's own colors.
// kind: 0 small uneven star, 1 torn burst, 2 glint, 3 brush stroke of a ring,
// 4 the soft pale halo behind a burst, 5 a whole torn ring, 6 a torn spindle.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

#include "res://view/effects/shaders/common.gdshaderinc"
#include "res://view/effects/shaders/heat.gdshaderinc"

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform vec2 size = vec2(1.0);
uniform float turn = 0.0;
uniform float age = 0.0;
uniform float lift = 0.45;
uniform float seed = 1.0;
uniform float power = 1.0;
// 0 keeps the middle in the fighter's color, for reduced flash.
uniform float white = 1.0;
uniform int kind = 1;
// 1 curls Shihou's shapes into rounded tongues; at 0 Itsuki's stay straight
// and cut.
uniform float curl = 0.0;
// How strong the soft dark behind the bright shape is.
uniform float dark = 0.6;
// How much heat the star and the torn burst lose over their life.
uniform float cool = 0.5;
// The small star on the spot: no ink or dark round it, whole to the end and
// thinner from its edges, so that it never lies on a face as a dark mark.
uniform float clean = 0.0;
// Until this share of its life its middle is white.
uniform float core = 0.0;

// The dark reaches a little past the shape.
const float MARGIN = 1.35;

// Arms of very uneven length and width round the circle.
float arms(float angle, float count, float salt, float sharp) {
	float a = angle / PI2 * count + salt;
	float cell = mod(floor(a), count);
	float id = cell + salt * 3.0;
	float middle = 0.5 + (hash(id + 2.0) - 0.5) * 0.5;
	float along = abs(fract(a) - middle) * 2.0;
	float reach = pow(hash(id), 1.6);
	float width = 0.25 + 0.6 * hash(id + 7.0);
	return reach * pow(clamp(1.0 - along / width, 0.0, 1.0), sharp);
}

// One torn ring with gaps in it, eaten as it spreads: heavy on the side toward
// +x, the way the turned blow is sent, thin opposite, with teeth of all lengths.
vec4 torn_ring(vec2 p, vec3 own) {
	float len = length(p);
	vec2 round_at = p / max(len, 0.001);
	float grow = 1.0 - pow(1.0 - age, 3.0);
	float rough = texture(noise, round_at * 0.55 + vec2(seed, age * 0.2)).r - 0.5;
	float fine = texture(noise, round_at * 1.4 + vec2(seed * 1.3, -age * 0.4)).r - 0.5;
	float radius = mix(0.55, 0.84, grow) + rough * 0.18 + fine * 0.05;
	float heavy = 0.35 + 1.5 * pow(0.5 + 0.5 * round_at.x, 2.0);
	float wide = max((0.07 * heavy + rough * 0.1) * (1.0 - age * 0.7) + fine * 0.03, 0.01);
	// Teeth outward, few of them long.
	float around = atan(p.y, p.x);
	float tooth = max(arms(around, 13.0, seed, 1.6), arms(around + 0.23, 7.0, seed + 4.0, 2.2))
			* (0.1 + 0.16 * heavy) * (1.0 - age);
	float off = len - radius;
	float d = off > 0.0 ? off - wide - tooth : -off - wide;
	float soft = max(fwidth(len), 0.004) * 1.3;
	float torn = texture(noise, round_at * 1.2 + vec2(seed * 2.0, len * 0.9)).g;
	float eat = 0.34 + smoothstep(0.2, 1.0, age) * 0.45;
	float kept = smoothstep(eat - 0.05, eat + 0.05, torn);
	// Two real gaps from the first tick, neither on the heavy side.
	float turn_at = around / PI2;
	float first = abs(fract(turn_at - 0.29 - 0.1 * hash(seed) + 0.5) - 0.5);
	float second = abs(fract(turn_at - 0.66 - 0.1 * hash(seed + 1.0) + 0.5) - 0.5);
	kept *= smoothstep(0.022, 0.03, first + fine * 0.02) * smoothstep(0.035, 0.044, second + fine * 0.02);
	// Out before its last tick, so that nothing of it pops away.
	kept *= 1.0 - smoothstep(0.65, 0.93, age);
	vec4 out_color = paint(vec4(0.0), own * 0.02, (1.0 - smoothstep(-soft, soft, d - 0.025)) * kept * (1.0 - age));
	float heat = clamp(0.4 - (d + wide) * 1.2 - age * 0.15, 0.15, 1.0);
	out_color = paint(out_color, heat_ramp(own, heat, power, white * 0.3), (1.0 - smoothstep(-soft, soft, d)) * kept);
	return light_add(out_color, own * power, exp(-abs(len - radius) * 9.0) * 0.3 * (1.0 - age) * kept);
}

// A long point-ended stroke with torn edges, gone from its ends inward.
vec4 torn_spindle(vec2 p, vec3 own) {
	float grow = 1.0 - pow(1.0 - clamp(age * 5.0, 0.0, 1.0), 3.0);
	float x = p.x / mix(0.6, 1.0, grow);
	float rough = texture(noise, vec2(x * 0.9 + seed, step(0.0, p.y) * 0.5)).r - 0.5;
	float fine = texture(noise, vec2(x * 3.4 + seed * 2.0, step(0.0, p.y) * 0.5 + 0.2)).r - 0.5;
	float profile = pow(max(1.0 - abs(x), 0.0), 0.9) * (1.0 - age * age);
	float wide = max(profile * (0.75 + rough * 0.6 + fine * 0.8), 0.0);
	float d = abs(p.y + rough * 0.25 * profile) - wide;
	float soft = max(fwidth(p.y), 0.01);
	float kept = step(abs(x), 1.0) * smoothstep(0.0, 0.03, wide)
			* smoothstep(-0.12, 0.02, fine + 0.55 - smoothstep(0.35, 1.0, age) - abs(x) * 0.3);
	vec4 out_color = paint(vec4(0.0), own * 0.02, (1.0 - smoothstep(-soft, soft, d - 0.14)) * kept * (1.0 - age));
	float heat = abs(p.y) < wide * 0.55 ? 0.9 : 0.4;
	return paint(out_color, heat_ramp(own, heat, power, white), (1.0 - smoothstep(-soft, soft, d)) * kept);
}

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, size * MARGIN, turn, lift);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * MARGIN;
	p.y = -p.y;
	// Two layers of noise sliding at different speeds bend the shape.
	vec2 warp = vec2(texture(noise, p * 0.45 + vec2(seed, -age * 0.5)).r,
			texture(noise, p * 0.45 + vec2(seed + 0.37, age * 0.3)).r) - 0.5;
	float fine = texture(noise, p * 1.3 + vec2(seed * 1.7 - age * 0.9, age * 0.6)).r;
	// Straight arms stay straight: they are torn far less.
	// The ring is a raised skirt seen from a little above, not a flat circle.
	if (kind == 3) {
		p.y = (p.y + 0.08) / 0.55;
	}
	vec2 q = p + warp * (kind == 2 ? 0.02 : mix(0.08, 0.3, curl));
	float r = length(q);
	float angle = atan(q.y, q.x) + curl * r * 3.2;
	float open = 1.0 - pow(1.0 - clamp(age * 2.8, 0.0, 1.0), 3.0);
	float soft = max(fwidth(r), 0.004) * 1.3;
	vec4 out_color = vec4(0.0);
	if (kind == 2) {
		// A small white-hot star with uneven arms: thin, sharp, gone at once.
		// Its arms go by getting thinner.
		float thin = 1.0 + age * 5.0;
		float radius = 0.1 * (1.0 - age) + max(arms(angle, 5.0, seed, 3.5 * thin),
				arms(angle + 0.6, 3.0, seed + 2.0, 5.0 * thin)) * 0.95;
		float body = 1.0 - smoothstep(-soft, soft, r - radius);
		float heat = clamp(1.05 - r / max(radius, 0.01) * 0.45, 0.0, 1.0);
		out_color = paint(out_color, heat_ramp(color.rgb, heat, power, white), body);
		out_color = light_add(out_color, color.rgb * power, exp(-r * 5.0) * 0.6);
	} else if (kind == 3) {
		// One brush stroke over less than half a circle, thick to thin and torn at
		// its end, centred on +x, the way the blow goes.
		float radius = mix(0.45, 0.95, 1.0 - pow(1.0 - age, 3.0));
		float along = atan(q.y, q.x) / (PI2 * 0.42) + 0.5;
		// Thin, thick, thin.
		float wide = 0.042 * (1.0 - age * 0.7) * pow(clamp(sin(along * 3.14159), 0.0, 1.0), 1.4);
		float d = abs(r - radius);
		float hair = texture(noise, vec2(along * 0.7 + seed, (r - radius) * 4.0)).g;
		float kept = smoothstep(-0.05, 0.05, hair - smoothstep(0.4, 1.0, along) * 0.6
				- smoothstep(0.3, 0.0, along) * 0.45);
		float body = (1.0 - smoothstep(wide - soft, wide + soft, d)) * step(0.0, along) * step(along, 1.0) * kept;
		body *= 1.0 - smoothstep(0.55, 0.95, age);
		out_color = paint(out_color, heat_ramp(color.rgb, 0.34 - d * 2.0 - age * 0.12, power * 0.3, white), body);
	} else if (kind == 5) {
		out_color = torn_ring(p, color.rgb);
	} else if (kind == 6) {
		out_color = torn_spindle(p, color.rgb);
	} else if (kind == 4) {
		float soft_out = exp(-r * r * 3.2) * (1.0 - smoothstep(0.8, 1.2, r));
		out_color = paint(out_color, mix(color.rgb, vec3(1.0), 0.45 * white), soft_out * 0.3 * (1.0 - smoothstep(0.2, 1.0, age)));
	} else {
		float radius;
		if (kind == 0) {
			radius = 0.3 + arms(angle, curl > 0.5 ? 5.0 : 7.0, seed, mix(1.0, 0.7, curl)) * 0.65
					+ arms(angle + 0.4, 4.0, seed + 4.0, mix(1.0, 2.0, curl)) * 0.45;
		} else {
			// Longest along the blow, which is +x, and torn all round.
			float along = 1.0 + 0.45 * pow(abs(cos(angle)), 3.0) * step(0.0, cos(angle));
			radius = (0.48 + arms(angle, curl > 0.5 ? 7.0 : 11.0, seed, mix(1.0, 0.65, curl)) * 0.5
					+ arms(angle + 0.3, 5.0, seed + 5.0, mix(1.1, 2.0, curl)) * 0.6
					+ (fine - 0.5) * mix(0.06, 0.24, curl)) * along * 0.85;
		}
		// All but full size on the first frame.
		radius *= mix(0.85, 1.0, open);
		radius *= 1.0 - 0.7 * clean * smoothstep(0.4, 0.85, age);
		float d = r - radius;
		float body = 1.0 - smoothstep(-soft, soft, d);
		// Eaten away from inside, never faded evenly.
		float eat = smoothstep(0.38, 1.0, age) * 1.25;
		float grain = fine * 0.65 + warp.x * 0.5 + 0.2 + (r / max(radius, 0.01)) * 0.35;
		float kept = smoothstep(eat - 0.05, eat + 0.05, grain);
		// A blade's burst is also cut apart along straight slits.
		float slit = abs(fract(dot(p, vec2(0.45, 0.9)) * 2.3 + seed) - 0.5);
		kept *= mix(smoothstep(-0.02, 0.02, slit - 0.3 * smoothstep(0.3, 1.0, age)), 1.0, curl);
		kept = mix(kept, 1.0 - smoothstep(0.5, 0.95, age), clean);
		// Soft dark first, so that the bright shape stands out on a pale arena.
		float halo = (1.0 - smoothstep(radius * 0.55, radius * 1.3 + 0.12, r + warp.y * 0.25));
		out_color = paint(out_color, color.rgb * 0.02, halo * dark * (1.0 - clean) * (1.0 - smoothstep(0.3, 0.85, age)));
		float near = 1.0 - clamp(r / max(radius, 0.01), 0.0, 1.0);
		// Never cooled to the dark end of the colors when clean.
		float heat = clamp(near * 0.85 + 0.2 + (fine - 0.5) * 0.35 - age * cool, mix(0.04, 0.25, clean), 1.0);
		float bright = mix(white, white * (1.0 - smoothstep(core - 0.03, core + 0.12, age)), clean);
		float ink = 1.0 - smoothstep(-soft, soft, d - 0.022);
		out_color = paint(out_color, heat_ramp(color.rgb, 0.02, power, white),
				clamp(ink - body, 0.0, 1.0) * kept * (1.0 - age) * (1.0 - clean));
		out_color = paint(out_color, heat_ramp(color.rgb, heat, power, bright), body * kept);
		// Holes keep a burning rim.
		float rim = kept * (1.0 - smoothstep(eat + 0.05, eat + 0.14, grain)) * step(0.02, eat);
		out_color = paint(out_color, heat_ramp(color.rgb, 0.6 - age * 0.35, power, white), body * rim * (1.0 - clean));
	}
	out_color *= above_floor(VERTEX, INV_VIEW_MATRIX);
	ALBEDO = out_color.rgb;
	ALPHA = clamp(out_color.a, 0.0, 1.0);
}
