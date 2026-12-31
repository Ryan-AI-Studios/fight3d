// An expanding ring. style: 0 clean, 1 brush stroke, 2 torn, 3 ground dust
// (ink puffs that never glow), 4 a standing bank of dust. flat_ground lies on the floor instead of facing.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform vec2 size = vec2(1.0);
uniform float turn = 0.0;
uniform float age = 0.0;
// Meters pulled toward the camera; negative puts a layer behind the fighter.
uniform float lift = 0.3;
uniform float seed = 1.0;
uniform float power = 1.0;
uniform float thickness = 0.1;
uniform int style = 0;
uniform bool flat_ground = false;
// A strong blow: it arrives whole and then only fades, so that it counts as one
// flash. Every other contact opens as it always has.
uniform bool once = false;
// A wave of haze on the floor: how far its color is paled, and how dense it is.
uniform float pale = 0.6;
uniform float dense = 0.5;

void vertex() {
	if (flat_ground) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(size.x, 0.0, 0.0, 0.0), vec4(0.0, 0.0, -size.y, 0.0),
				vec4(0.0, 1.0, 0.0, 0.0), vec4(MODEL_MATRIX[3].xyz + vec3(0.0, 0.02, 0.0), 1.0));
	} else {
		MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, size, turn, lift);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float grow = 1.0 - pow(1.0 - clamp(age, 0.0, 1.0), 3.0);
	float fade = 1.0 - smoothstep(0.35, 1.0, age);
	vec4 n = texture(noise, vec2(angle / PI2 * 3.0 + seed, r * 0.4 + seed));
	// Once: dust still rolls out, from wider; a ring of light holds its place
	// and width, as either edge moving would light new ground every tick.
	float from = once ? (style >= 3 ? 0.5 : 0.85) : 0.12;
	float radius = mix(from, 0.88, grow);
	float wide = thickness * (once && style < 3 ? 0.8 : mix(1.0, 0.18, age));
	float soft = max(fwidth(r), 0.002);
	vec4 out_color = vec4(0.0);
	if (style < 2 && flat_ground) {
		// A wave of haze over the floor with gaps in it, never a drawn circle.
		// Read from a small mip of the noise: its grain would speckle the edge.
		float torn = textureLod(noise, p * 0.7 + vec2(seed, age * 0.2), 2.0).r;
		float d = (r - radius - (torn - 0.5) * 0.2) / (0.1 + 0.08 * age);
		// Paled less, it keeps the fighter's color, and is never the brighter for it.
		vec3 light_of = vec3(0.2126, 0.7152, 0.0722);
		vec3 pale_color = mix(color.rgb, vec3(0.75, 0.72, 0.68), 0.6);
		vec3 tint = mix(color.rgb, vec3(0.75, 0.72, 0.68), pale);
		tint *= min(1.0, dot(pale_color, light_of) / max(dot(tint, light_of), 0.001));
		out_color = paint(out_color, tint, exp(-d * d) * smoothstep(0.2, 0.75, torn + 0.1) * fade * dense
				* (1.0 - smoothstep(0.88, 1.0, r)));
	} else if (style == 3) {
		vec4 puff = textureLod(noise, p * 0.7 + vec2(seed, -age * 0.25), 3.0);
		float band = smoothstep(radius - 0.55, radius - 0.1, r) * (1.0 - smoothstep(radius - 0.15, radius + 0.25, r));
		float cloud = smoothstep(0.05, 0.85, puff.r - age * 0.2);
		vec3 dust = mix(color.rgb * 0.45, color.rgb, smoothstep(radius - 0.2, radius, r));
		out_color = paint(out_color, dust, band * cloud * fade * 0.85);
	} else if (style == 4) {
		// A low row of round puffs rolling outward and breaking up.
		vec2 q = vec2(p.x, 1.0 - UV.y);
		vec4 puff = textureLod(noise, q * vec2(0.9, 0.6) + vec2(seed, -age * 0.3), 2.5);
		float body = 0.0;
		float lit = 0.0;
		for (int i = 0; i < 7; i++) {
			float id = float(i) * 5.7 + seed;
			// Every second one sits higher, so that the top is scalloped.
			vec2 centre = vec2((float(i) / 6.0 * 2.0 - 1.0) * (0.2 + 0.52 * grow),
					0.26 + 0.14 * float(i % 2) + 0.12 * hash(id));
			vec2 reach = vec2(0.23, 0.34) * (0.7 + 0.55 * hash(id + 1.0)) * (0.7 + 0.3 * grow);
			float far = length((q - centre) / reach) + (puff.r - 0.5) * 0.55;
			float here = 1.0 - smoothstep(0.6, 1.25, far);
			// Each is lighter on its own top, which keeps the round shapes apart.
			lit = mix(lit, smoothstep(-0.8, 0.9, (q.y - centre.y) / reach.y), here);
			body += here * (1.0 - body);
		}
		body *= smoothstep(age * 0.6 - 0.4, age * 0.6 + 0.2, puff.r)
				* (1.0 - smoothstep(0.85, 1.0, abs(q.x))) * (1.0 - smoothstep(0.85, 1.0, q.y));
		vec3 dust = mix(color.rgb * 0.6, color.rgb * 1.15, lit);
		out_color = paint(out_color, dust, body * fade * 0.85);
	} else {
		float wobble = style == 1 ? (texture(noise, vec2(angle / PI2 + seed, seed)).r - 0.5) * 0.07 : 0.0;
		float d = abs(r - radius - wobble);
		float w = wide;
		float breaks = 1.0;
		if (style == 0 && thickness > 0.05) {
			float piece = fract(angle / PI2 * 5.0 + seed);
			w *= mix(1.0, smoothstep(0.0, 0.35, piece) * (1.0 - smoothstep(0.55, 0.95, piece)), smoothstep(0.1, 0.5, age));
		}
		if (style == 1) {
			// One brush stroke: fat where it starts, dry where it ends.
			float sweep = fract((angle + seed * PI2) / PI2 - (once ? 0.0 : age * 0.3));
			w *= mix(1.9, 0.2, sweep);
			float bristle = texture(noise, vec2(sweep * 0.3 + seed, (r - radius) * 3.5)).g;
			breaks = smoothstep(0.34, 0.5, bristle + 0.42 - sweep * 0.55) * (1.0 - smoothstep(0.7, 0.85, sweep))
					* smoothstep(0.0, 0.03, sweep);
		}
		float body = (1.0 - smoothstep(w - soft, w + soft, d)) * breaks;
		if (style == 2) {
			// Not a circle but a crown of inked speed lines flying outward.
			float a = angle / PI2 * 44.0 + seed;
			float id = floor(a);
			// The one spike cut by the jump of atan() keeps one number.
			if (id < floor(seed) - 21.0) {
				id += 44.0;
			}
			float from = radius * (0.72 + hash(id) * 0.3);
			float to = from + 0.1 + hash(id + 9.0) * 0.3 * (1.0 - age);
			float along = clamp((r - from) / max(to - from, 0.001), 0.0, 1.0);
			float half_width = (0.12 + 0.3 * hash(id + 4.0)) * sin(along * 3.14159) * (1.0 - age);
			float across = abs(fract(a) - 0.5);
			float soft_a = max(fwidth(angle / PI2 * 44.0), 0.02);
			soft_a = min(soft_a, 0.2);
			float in_line = step(from, r) * step(r, to) * step(0.35, hash(id + 2.0));
			body = (1.0 - smoothstep(half_width - soft_a, half_width + soft_a, across)) * in_line;
			// The outline stops short of the next spike's share of the circle.
			float ink_width = min(half_width * 2.0, 0.5 - soft_a);
			float ink = (1.0 - smoothstep(ink_width - soft_a, ink_width + soft_a, across)) * in_line;
			out_color = paint(out_color, vec3(0.004, 0.002, 0.008), ink * fade);
			out_color = paint(out_color, color.rgb * (1.0 + power), body * fade);
			out_color = paint(out_color, vec3(1.0) * (1.0 + power), body * fade * step(across, half_width * 0.4) * (1.0 - age));
			body = 0.0;
			d = 10.0;
		}
		out_color = paint(out_color, color.rgb * (1.0 + power), body * fade * (style == 1 ? 0.9 : 1.0));
		float line = (1.0 - smoothstep(w * 0.25 - soft, w * 0.25 + soft, d)) * breaks * (style == 2 ? 0.0 : 1.0);
		out_color = paint(out_color, vec3(1.0) * (1.0 + power), line * fade * (1.0 - age) * step(0.01, power));
		out_color = light_add(out_color, color.rgb * power, exp(-d * 16.0) * fade * breaks * 0.18);
	}
	if (style == 4) {
		// The feet of the puffs fade into the floor, never a straight line.
		out_color *= smoothstep(0.0, 0.13, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y);
	}
	out_color *= open_mask(VERTEX, VIEW_MATRIX);
	ALBEDO = out_color.rgb;
	ALPHA = clamp(out_color.a, 0.0, 1.0);
}
