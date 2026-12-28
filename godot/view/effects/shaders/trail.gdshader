// The weapon trail. A fixed strip whose points are set here from the blade's
// recent places. UV.x runs from the blade (0) to the oldest point (1), UV.y
// from the inner end of the blade (0) to the tip (1).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "common.gdshaderinc"

uniform vec3 inner[32];
uniform vec3 outer[32];
uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform int style = 0;
uniform float fade = 1.0;
uniform float seed = 1.0;
uniform float power = 1.0;

void vertex() {
	int i = int(VERTEX.x);
	vec3 at = mix(inner[i], outer[i], VERTEX.y);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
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
	float alive = fade * (1.0 - smoothstep(0.8, 1.0, u));
	if (style == 0) {
		// Flat cel bands with sharp speed lines torn out of the body.
		// The cel body stops short of the strip's edge, to leave room for its line.
		float edge = top - 0.035;
		float body = smoothstep(cut - soft, cut + soft, v) * (1.0 - smoothstep(edge - soft, edge + soft, v));
		float height = clamp((v - cut) / max(edge - cut, 0.001), 0.0, 1.0);
		float gaps = step(0.42, n.g + (height - 0.45) * 1.1 - u * 0.35);
		out_color = paint(out_color, color.rgb * 0.55, body * gaps * alive * 0.82);
		out_color = paint(out_color, color.rgb * (1.1 + power), body * step(0.6, height) * alive);
		out_color = paint(out_color, vec3(1.0) * (0.8 + 1.2 * power), body * step(0.88 + u * 0.1, height) * alive);
		float line = smoothstep(edge - 0.01, edge, v) * (1.0 - smoothstep(edge + 0.02, edge + 0.035, v));
		out_color = paint(out_color, vec3(0.004, 0.006, 0.02), line * alive * (1.0 - u));
	} else if (style == 1) {
		// Wet ink drawn by a loaded brush that runs dry along its length.
		float ragged = (n.r - 0.5) * 0.3 * (0.25 + u);
		float body = smoothstep(cut - 0.14, cut + 0.1, v + ragged) * (1.0 - smoothstep(top - 0.03, top + 0.02, v + ragged * 0.3));
		float height = clamp((v - cut) / max(top - cut, 0.001), 0.0, 1.0);
		float hair = texture(noise, vec2(u * 0.22 + seed, v * 3.2)).g;
		float bristle = smoothstep(0.34, 0.52, hair + (1.0 - u) * 0.3 - 0.08);
		vec3 wash = mix(color.rgb * 0.16, color.rgb * 0.95, smoothstep(0.1, 0.7, height));
		out_color = paint(out_color, wash, body * bristle * alive * 0.9);
		float off = (height - 0.8 - (n2.r - 0.5) * 0.25) * 8.0;
		float silk = exp(-off * off);
		out_color = paint(out_color, mix(color.rgb, vec3(1.0), 0.25) * (1.2 + power), silk * body * alive);
		float from_top = (v - top + 0.05) * 30.0;
		float core = exp(-from_top * from_top) * (1.0 - u * 1.15);
		out_color = paint(out_color, vec3(1.0, 1.0, 0.96) * (1.0 + 1.4 * power), clamp(core, 0.0, 1.0) * alive);
		float fleck = step(0.82, n2.b) * step(0.62, n.r) * body * (1.0 - u * 0.5);
		out_color = light_add(out_color, mix(color.rgb, vec3(0.9, 1.0, 0.8), 0.5) * (1.0 + power), fleck * alive);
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
	ALBEDO = out_color.rgb;
	ALPHA = clamp(out_color.a, 0.0, 1.0);
}
