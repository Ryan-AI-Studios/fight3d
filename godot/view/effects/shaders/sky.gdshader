// A muted painted sky with layered ink-wash ridges, so fighters stand in front
// of calm, low-contrast shapes.
shader_type sky;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
// A pale mist lying low all round, behind the fighters.
uniform vec3 mist_color = vec3(0.2);
// See COURT_LIGHT in arena_mood.gd.
uniform float light = 1.0;

void sky() {
	vec3 d = EYEDIR;
	float around = atan(d.z, d.x) / 6.28318530718;
	float up = d.y;
	vec3 low = vec3(0.23, 0.215, 0.205);
	vec3 high = vec3(0.075, 0.09, 0.13);
	vec3 color = mix(low, high, smoothstep(0.0, 0.3, up));
	float wash = texture(noise, vec2(around * 2.0, up * 3.0)).r;
	float streak = texture(noise, vec2(around * 3.0 + 0.3, up * 9.0)).r;
	color += vec3(0.035, 0.033, 0.032) * smoothstep(0.45, 0.75, wash * 0.6 + streak * 0.4);
	// Three ridges, each darker and lower than the one behind, fading into haze.
	float nearest = 0.0;
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		float ridge = texture(noise, vec2(around * (2.0 + f) + f * 0.37, 0.2 + f * 0.31)).r;
		float fine = texture(noise, vec2(around * 11.0 + f * 0.7, 0.6 + f * 0.13)).r;
		float height = 0.13 - f * 0.055 + (ridge - 0.5) * (0.34 - f * 0.07) + (fine - 0.5) * 0.025;
		float inside = 1.0 - smoothstep(height - 0.002, height + 0.002, up);
		vec3 rock = mix(vec3(0.11, 0.122, 0.155), vec3(0.045, 0.052, 0.066), f * 0.5);
		rock = mix(rock, low * 0.95, (1.0 - smoothstep(height - 0.075, height - 0.01, up)) * 0.85);
		color = mix(color, rock, inside);
		if (i == 2) {
			nearest = inside;
		}
	}
	color = mix(light * vec3(0.13, 0.128, 0.13), color, smoothstep(-0.12, -0.005, up));
	// Thinned ink on paper: brightest at the height of the fighters' shoulders,
	// thinning upward into the ridges, never quite even, and standing still.
	float blot = texture(noise, vec2(around * 4.0 + 0.17, up * 5.0)).r;
	float dab = texture(noise, vec2(around * 13.0 + 0.41, up * 9.0)).r;
	float lying = (1.0 - smoothstep(-0.02, 0.12, up)) * smoothstep(-0.3, -0.06, up);
	// The nearest ridge shows faintly through it.
	lying *= 0.9 - 0.3 * nearest;
	vec3 pale = mist_color * (1.0 + (blot - 0.5) * 0.45 + (dab - 0.5) * 0.25);
	COLOR = mix(color * 0.72, pale, lying);
}
