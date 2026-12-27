// A quiet stone court: soft blotches and two worn rings for judging distance.
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float radius = 9.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float wide = texture(noise, world.xz * 0.07).r;
	float fine = texture(noise, world.xz * 0.45).r;
	float speck = texture(noise, world.xz * 1.6).b;
	vec3 color = mix(vec3(0.075, 0.075, 0.085), vec3(0.135, 0.128, 0.122), smoothstep(0.3, 0.7, wide * 0.65 + fine * 0.35));
	color *= 0.92 + speck * 0.16;
	float r = length(world.xz) / radius;
	float worn = smoothstep(0.35, 0.65, fine);
	float ring = (1.0 - smoothstep(0.003, 0.006, abs(r - 0.33))) + (1.0 - smoothstep(0.004, 0.008, abs(r - 0.7)));
	color = mix(color, vec3(0.2, 0.18, 0.155), ring * worn * 0.7);
	color *= 1.0 - smoothstep(0.82, 1.0, r) * 0.45;
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
