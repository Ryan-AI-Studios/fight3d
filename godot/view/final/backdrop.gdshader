// What he stands before at the end: the ink, and behind him the tear with the
// pale paper showing through, so that his back stands out against it.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 ink : source_color = vec3(0.035, 0.045, 0.085);
uniform vec3 paper : source_color = vec3(0.78, 0.75, 0.69);
uniform vec2 size = vec2(16.0, 9.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

float rough(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.7) * 0.3 + noise(p * 7.1) * 0.15;
}

void fragment() {
	// In metres from the middle, up positive.
	vec2 at = (UV - vec2(0.5)) * size * vec2(1.0, -1.0);
	float x = at.x + at.y * 0.09;
	float half_wide = 0.42 + (rough(vec2(at.y * 3.5, 2.0)) - 0.5) * 0.45;
	float inside = smoothstep(0.015, -0.015, abs(x) - half_wide);
	float edge = smoothstep(0.06, 0.0, abs(abs(x) - half_wide - 0.03));
	vec3 pale = paper * (0.72 + 0.34 * rough(at * vec2(5.0, 1.2)));
	vec3 dark = ink * (0.8 + 0.5 * rough(at * vec2(1.3, 0.6)));
	ALBEDO = mix(mix(dark, pale, inside), paper, edge * 0.8);
}
