// Jagged cracks running out from where a slam landed, dark on the stone.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float seed = 0.0;

const float ARMS = 9.0;

float hash(float n) {
	return fract(sin(n * 91.17 + seed * 7.13) * 43758.5453);
}

// A bent line: a new kink every step outward.
float wobble(float r, float arm) {
	float step_at = r * 7.0;
	float i = floor(step_at);
	return mix(hash(arm * 31.0 + i), hash(arm * 31.0 + i + 1.0), fract(step_at)) - 0.5;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// Never from (0, 0), which atan leaves undefined.
	float turn = atan(p.y, r > 0.0 ? p.x : 1.0) / TAU + 0.5;
	float dark = 0.0;
	for (float a = 0.0; a < ARMS; a += 1.0) {
		float at = (a + hash(a) * 0.7) / ARMS;
		float reach = 0.45 + 0.55 * hash(a + 17.0);
		float off = fract(turn - at + 0.5) - 0.5;
		float away = abs(off * TAU * r + wobble(r, a) * 0.16 * smoothstep(0.0, 0.25, r));
		float wide = max(0.028 * (1.0 - r / reach), 0.0);
		dark = max(dark, (1.0 - smoothstep(wide * 0.5, wide + 0.006, away)) * step(r, reach));
	}
	// A broken rim close in.
	float rim = abs(r - 0.2 - wobble(abs(turn - 0.5) * 6.0, 40.0) * 0.08);
	dark = max(dark, (1.0 - smoothstep(0.006, 0.02, rim)) * step(0.45, hash(floor(turn * 11.0) + 3.0)));
	ALBEDO = vec3(0.012, 0.011, 0.012);
	ALPHA = dark * 0.85;
}
