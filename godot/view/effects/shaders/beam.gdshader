// The beam: a strip turned to face the camera along its own line.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform vec3 from_point;
uniform vec3 to_point = vec3(1.0, 0.0, 0.0);
uniform float width = 0.6;
uniform float clock = 0.0;
uniform float strength = 1.0;
uniform float power = 1.0;
uniform int style = 0;

varying float along_v;

void vertex() {
	vec3 a = (VIEW_MATRIX * vec4(from_point, 1.0)).xyz;
	vec3 b = (VIEW_MATRIX * vec4(to_point, 1.0)).xyz;
	vec3 dir = normalize(b - a);
	vec3 side = normalize(cross(dir, normalize(-(a + b) * 0.5)));
	along_v = UV.x * length(to_point - from_point);
	VERTEX = mix(a, b, UV.x) + side * (UV.y - 0.5) * width * 2.0;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float y = (UV.y - 0.5) * 2.0;
	float x = along_v;
	float len = length(to_point - from_point);
	// A narrow throat at the source and a rounded, pointed head.
	float shape = mix(0.35, 1.0, smoothstep(0.0, 0.7, x)) * sqrt(clamp((len - x) / 0.55, 0.0, 1.0));
	vec4 n = texture(noise, vec2(x * 0.22 - clock * 2.6, y * 0.35 + 0.1));
	vec4 n2 = texture(noise, vec2(x * 0.6 - clock * 4.1, y * 0.9 + 0.6));
	float edge = shape * (0.56 + (n.r - 0.5) * 0.45);
	float soft = max(fwidth(y), 0.01);
	float d = abs(y);
	float body = 1.0 - smoothstep(edge - soft, edge + soft, d);
	vec4 out_color = vec4(0.0);
	if (style == 0) {
		float ink = 1.0 - smoothstep(edge + 0.07 - soft, edge + 0.07 + soft, d);
		out_color = paint(out_color, vec3(0.004, 0.006, 0.025), ink * step(0.001, shape) * 0.9);
		out_color = paint(out_color, color.rgb * (0.85 + 0.6 * power), body);
		float streak = step(0.68, texture(noise, vec2(x * 0.16 - clock * 3.3, y * 1.3)).g) * step(d, edge * 0.82);
		out_color = paint(out_color, mix(color.rgb, vec3(1.0), 0.3) * (1.0 + 0.5 * power), streak);
	} else if (style == 1) {
		out_color = paint(out_color, color.rgb * mix(0.9, 0.2, smoothstep(0.3, 1.0, d / max(edge, 0.001))), body * 0.92);
		// Two silk strands winding round the shaft.
		for (int k = 0; k < 2; k++) {
			float wave = sin(x * 3.4 - clock * 22.0 + float(k) * 3.14159) * edge * 1.15;
			float strand = 1.0 - smoothstep(0.03, 0.09, abs(y - wave));
			out_color = paint(out_color, mix(color.rgb, vec3(1.0), 0.3) * (1.3 + power), strand * step(0.01, shape));
		}
	} else {
		float tooth = abs(fract(x * 1.8 - clock * 7.0) - 0.5) * 2.0;
		float outer = edge + tooth * 0.26 * shape;
		out_color = paint(out_color, vec3(0.004, 0.002, 0.008), 1.0 - smoothstep(outer - soft, outer + soft, d));
		out_color = paint(out_color, color.rgb * (0.9 + power), body * step(0.34, n2.g + 0.1));
	}
	float core = 1.0 - smoothstep(shape * 0.24 - soft, shape * 0.24 + soft, d - (n2.r - 0.5) * 0.09);
	out_color = paint(out_color, vec3(1.0) * (1.15 + 0.55 * power), core * step(0.01, shape));
	out_color = light_add(out_color, color.rgb * power, exp(-max(d - edge, 0.0) * 5.0) * 0.22 * (1.0 - body)
			* shape * (1.0 - smoothstep(0.75, 1.0, d)));
	ALBEDO = out_color.rgb * strength;
	ALPHA = clamp(out_color.a * strength, 0.0, 1.0);
}
