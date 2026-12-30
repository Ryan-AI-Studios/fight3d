// The weapon trail. A fixed strip whose points are set here from the blade's
// recent places. UV.x runs from the blade (0) to the oldest point (1), UV.y
// from the inner end of the blade (0) to the tip (1).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "common.gdshaderinc"
#include "heat.gdshaderinc"

uniform vec3 inner[32];
uniform vec3 outer[32];
uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform int style = 0;
uniform float fade = 1.0;
// How solid the whole ribbon is; its shape is the same at any.
uniform float solid = 1.0;
// 0 to 1 after a contact: the ribbon goes from its old end toward the blade.
uniform float eaten = 0.0;
uniform float seed = 1.0;
uniform float power = 1.0;
// The one struck by a heavy blow, in the world; w is 1 when there is one.
uniform vec4 behind = vec4(0.0);

// Below 1 where the ribbon is short for its width: a stub thins to a sliver
// and never stands as a wedge.
varying float stub;

void vertex() {
	int i = int(VERTEX.x);
	stub = clamp(distance(outer[0], outer[31]) / max(distance(inner[0], outer[0]) * 2.8, 0.01), 0.0, 1.0);
	vec3 at = mix(inner[i], outer[i], VERTEX.y);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	if (behind.w > 0.5) {
		// Out along the line of sight, past him: the same place on screen.
		float past_him = 0.5 - (VIEW_MATRIX * vec4(behind.xyz, 1.0)).z;
		VERTEX *= max(1.0, past_him / max(-VERTEX.z, 0.1));
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float u = UV.x;
	float v = UV.y;
	float soft = max(fwidth(v), 0.01);
	vec4 n = texture(noise, vec2(u * 0.55 + seed, v * 2.6));
	vec4 n2 = texture(noise, vec2(u * 1.9 - seed, v * 0.9));
	// The inner edge eats outward with age, which is what tapers the shape.
	float cut = mix(0.0, 0.93, pow(max(u, 0.0), 0.75));
	float top = mix(1.0, 0.985, u);
	vec4 out_color = vec4(0.0);
	float alive = fade * solid * (1.0 - smoothstep(0.8, 1.0, u));
	if (style < 2) {
		// Hot at the cutting edge, torn and thinning toward the tail, and at the
		// end it thins away to the edge. Itsuki's is straight, with an ink line;
		// Shihou's waves.
		float wave = style == 1 ? sin(u * 11.0 + seed * 6.0) * 0.07 * u : 0.0;
		// Below the strip's edge even at a wave's crest, or it is cut flat there.
		float edge = top - (style == 0 ? 0.03 : 0.07 * u + 0.01) + wave;
		float inner_edge = edge - max(edge - cut - wave, 0.0) * pow(fade, 4.0)
				* mix(1.0, stub * stub, clamp((1.0 - fade) * 5.0, 0.0, 1.0));
		float ragged = (n.r - 0.5) * (style == 1 ? 0.3 : 0.14) * (0.3 + u);
		float body = smoothstep(inner_edge - soft, inner_edge + soft, v + ragged)
				* (1.0 - smoothstep(edge - soft, edge + soft, v)) * step(0.001, fade);
		float height = clamp((v - inner_edge) / max(edge - inner_edge, 0.001), 0.0, 1.0);
		float streak = texture(noise, vec2(u * 0.3 + seed, v * 3.0)).g;
		float kept = smoothstep(-0.04, 0.04, streak + height * 0.5 - u * 0.95 + 0.12);
		float heat = clamp(height * 0.62 + 0.04 - u * 0.3 + (streak - 0.5) * 0.3, 0.02, 1.0);
		out_color = paint(out_color, heat_ramp(color.rgb, heat, power, clamp(power, 0.0, 1.0)),
				body * kept * (1.0 - smoothstep(0.85, 1.0, u)));
		if (style == 0) {
			float line = smoothstep(edge - 0.006, edge, v) * (1.0 - smoothstep(edge + 0.02, edge + 0.035, v));
			out_color = paint(out_color, vec3(0.004, 0.006, 0.02), line * (1.0 - u) * fade);
		}
		out_color *= solid;
	} else {
		// A torn black stroke with a thin hard edge of light on the cutting side.
		float tooth = abs(fract(u * 9.0 + seed + n2.r) - 0.5) * 2.0;
		float ragged = (tooth - 0.5) * 0.22 * (0.2 + u) + (n.r - 0.5) * 0.2;
		float body = smoothstep(cut - soft, cut + soft, v + ragged) * (1.0 - smoothstep(top - soft, top + soft, v));
		float height = clamp((v - cut) / max(top - cut, 0.001), 0.0, 1.0);
		float scratch = step(0.3, n.g - u * 0.25 + height * 0.2);
		out_color = paint(out_color, vec3(0.006, 0.002, 0.012), body * scratch * alive * 0.93);
		float glow_band = step(0.56 + (n2.g - 0.5) * 0.5, height);
		out_color = paint(out_color, color.rgb * (0.9 + power), body * glow_band * alive);
		float core = step(0.88 + u * 0.1, height);
		out_color = paint(out_color, vec3(1.0) * (1.0 + 1.5 * power), body * core * alive);
	}
	if (eaten > 0.0) {
		float torn = texture(noise, vec2(u * 0.7 + seed, v * 2.2)).g - 0.5;
		float gone = smoothstep(-0.03, 0.03, u - (1.0 - eaten * 1.15) + torn * 0.35);
		// The blade's end breaks into strands as well, never one straight edge.
		float tooth = texture(noise, vec2(u * 0.4 - seed, v * 6.0)).r;
		float broken = smoothstep(-0.02, 0.02, 0.42 * smoothstep(0.25, 0.75, tooth) - u);
		out_color *= (1.0 - gone) * (1.0 - broken);
	}
	ALBEDO = out_color.rgb;
	ALPHA = clamp(out_color.a, 0.0, 1.0);
}
