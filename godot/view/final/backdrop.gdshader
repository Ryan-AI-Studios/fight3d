// What he stands before at the end: the ink, and behind him the tear with the
// pale paper showing through, so that his back stands out against it.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 ink : source_color = vec3(0.035, 0.045, 0.085);
uniform vec3 paper : source_color = vec3(0.78, 0.75, 0.69);
uniform vec2 size = vec2(16.0, 9.0);
// How much of the white is kept: less with reduced flash, as this is wide.
uniform float white = 1.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

float rough(vec2 p) {
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float out_of = noise(p) * 0.55;
	p = turn * p * 2.3;
	out_of += noise(p) * 0.3;
	p = turn * p * 2.1;
	return out_of + noise(p) * 0.15;
}

void fragment() {
	// In metres from the middle, up positive.
	vec2 at = (UV - vec2(0.5)) * size * vec2(1.0, -1.0);
	float x = at.x + at.y * 0.09;
	float half_wide = 0.44 + (rough(vec2(at.y * 2.2, 2.0)) - 0.5) * 0.4
			+ (noise(vec2(at.y * 23.0, 7.0)) - 0.5) * 0.04;
	float over = abs(x) - half_wide;
	float soft = fwidth(over) + 0.004;
	float inside = 1.0 - smoothstep(-soft, soft, over);
	float fibre = 0.012 + 0.05 * pow(noise(vec2(at.y * 8.0, 11.0)), 2.0);
	float edge = smoothstep(-soft, soft, over) * (1.0 - smoothstep(fibre - soft, fibre + soft,
			over + (noise(at * 60.0) - 0.5) * 0.025));
	// Washed paper: broad soft patches and a fine grain, the same every way.
	vec3 pale = paper * (0.82 + 0.2 * rough(at * 1.4) + 0.07 * noise(at * 70.0));
	vec3 dark = ink * (0.8 + 0.5 * rough(at * 0.9));
	ALBEDO = mix(mix(dark, pale * white, inside), paper * 1.08 * white, edge);
}
