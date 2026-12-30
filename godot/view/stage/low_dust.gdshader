// A ring of dust rolling out close to the floor, ragged along its top and gone
// as it spreads. It stays below the knee.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float seed = 0.0;
uniform float age = 0.0;
uniform vec4 color : source_color = vec4(0.56, 0.51, 0.46, 1.0);

varying vec3 local;

void vertex() {
	local = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	// Round the ring from the model's own place, so there is no seam.
	vec2 round_at = normalize(local.xz);
	float height = clamp(local.y / 0.34 + 0.5, 0.0, 1.0);
	float cloud = noise(round_at * 5.0 + vec2(seed, height * 2.0 - age * 2.0)) * 0.65
			+ noise(round_at * 13.0 + vec2(age, seed + height * 5.0)) * 0.35;
	float top = smoothstep(0.0, 0.3, cloud - height * 0.7);
	ALBEDO = color.rgb * (0.85 + 0.3 * cloud);
	ALPHA = top * smoothstep(0.0, 0.15, height) * pow(1.0 - age, 1.6) * 0.55;
}
