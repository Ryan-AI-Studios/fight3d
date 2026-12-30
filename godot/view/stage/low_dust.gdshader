// One puff of the dust a slam rolls out: light warm, soft at its edge and lumpy
// inside, eaten from its trailing side as it goes. It faces the camera.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float seed = 0.0;
uniform float age = 0.0;
// Which way out is on screen: -1 to the left, 1 to the right.
uniform float outward = 0.0;
uniform float strength = 0.9;
// Under one and a half times the floor's brightness.
uniform vec4 color : source_color = vec4(0.565, 0.525, 0.48, 1.0);

float hash(vec2 p) {
	// No sine: a graphics card's is too coarse here and leaves square steps.
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(INV_VIEW_MATRIX[0].xyz * length(MODEL_MATRIX[0].xyz), 0.0),
			vec4(INV_VIEW_MATRIX[1].xyz * length(MODEL_MATRIX[1].xyz), 0.0),
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Kept small: a large number loses the noise its grain.
	float own = mod(seed, 9.7);
	float lumps = noise(UV * 3.0 + own * 2.3) * 0.65 + noise(UV * 6.5 - own) * 0.35;
	// A soft round body with a lumpy rim, flatter underneath.
	float edge = 1.0 - smoothstep(0.45, 1.0, length(p) + (0.5 - lumps) * 0.9);
	// The lumps must not reach the quad's own straight sides.
	edge *= 1.0 - smoothstep(0.7, 1.0, max(abs(p.x), abs(p.y)));
	// Soft into the floor, where the quad meets it.
	edge *= smoothstep(0.0, 0.3, 1.0 - UV.y);
	// The side it came from goes first.
	float from_behind = p.x * outward + (lumps - 0.5) * 0.9;
	float kept = smoothstep(-0.25, 0.25, from_behind - mix(-1.6, 0.7, smoothstep(0.2, 1.0, age)));
	// Lit from above, shaded underneath and between the lumps.
	ALBEDO = color.rgb * (0.72 + 0.45 * lumps + 0.14 * (-p.y));
	ALPHA = edge * kept * (1.0 - smoothstep(0.55, 1.0, age)) * strength;
}
