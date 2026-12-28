// The reach of the Final Stroke, as one brush line on the floor.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float reach = 2.5;
uniform float size = 5.4;
uniform float strength = 0.25;
uniform vec3 color : source_color = vec3(0.92, 0.93, 0.98);

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 at = (UV - vec2(0.5)) * size;
	float far = length(at);
	vec2 round = at / max(far, 0.001);
	float wobble = (noise(round * 4.0) - 0.5) * 0.04;
	float wide = 0.012 + 0.022 * noise(round * 2.3 + 7.0);
	float line = 1.0 - smoothstep(wide * 0.3, wide + fwidth(far), abs(far - reach - wobble));
	// Bristles: the stroke is thinner in places along its length.
	float bristle = 0.55 + 0.45 * noise(round * 23.0 + vec2(far * 45.0));
	ALBEDO = color;
	ALPHA = line * bristle * strength;
}
