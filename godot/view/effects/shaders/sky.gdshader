// A muted painted sky with layered ink-wash ridges, so fighters stand in front
// of calm, low-contrast shapes.
shader_type sky;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 d = EYEDIR;
	float around = atan(d.z, d.x) / 6.28318530718;
	float up = d.y;
	vec3 low = vec3(0.23, 0.215, 0.205);
	vec3 high = vec3(0.075, 0.09, 0.13);
	vec3 color = mix(low, high, smoothstep(0.0, 0.3, up));
	float wash = texture(noise, vec2(around * 2.0, up * 3.0)).r;
	float streak = texture(noise, vec2(around * 3.0 + 0.3, up * 9.0)).g;
	color += vec3(0.035, 0.033, 0.032) * smoothstep(0.45, 0.75, wash * 0.6 + streak * 0.4);
	// Three ridges, each darker and lower than the one behind, fading into haze.
	for (int i = 0; i < 3; i++) {
		float f = float(i);
		float ridge = texture(noise, vec2(around * (2.0 + f) + f * 0.37, 0.2 + f * 0.31)).r;
		float fine = texture(noise, vec2(around * 11.0 + f * 0.7, 0.6 + f * 0.13)).r;
		float height = 0.13 - f * 0.055 + (ridge - 0.5) * (0.34 - f * 0.07) + (fine - 0.5) * 0.025;
		float inside = 1.0 - smoothstep(height - 0.002, height + 0.002, up);
		vec3 rock = mix(vec3(0.11, 0.122, 0.155), vec3(0.045, 0.052, 0.066), f * 0.5);
		rock = mix(rock, low * 0.95, (1.0 - smoothstep(height - 0.075, height - 0.01, up)) * 0.85);
		color = mix(color, rock, inside);
	}
	color = mix(vec3(0.13, 0.128, 0.13), color, smoothstep(-0.12, -0.005, up));
	// Darker than the fighters, so that they stand off it.
	COLOR = color * 0.72;
}
