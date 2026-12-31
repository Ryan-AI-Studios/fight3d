// A quiet stone court: soft blotches and two worn rings for judging distance.
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float radius = 9.0;
// Under the fighters: across the floor, radius and darkness. Eight, so that each
// has both feet, hips and head.
uniform vec4 spots[8];
uniform float bare = 0.0;
// See COURT_LIGHT in arena_mood.gd.
uniform float light = 1.0;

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
	// Flatter than bare stone: the light below would draw the blotches so hard that
	// they flicker past as the camera moves.
	color = mix(vec3(0.105, 0.1015, 0.1035), color, mix(0.45, 1.0, bare));
	float r = length(world.xz) / radius;
	float worn = smoothstep(0.35, 0.65, fine);
	float ring = (1.0 - smoothstep(0.003, 0.006, abs(r - 0.33))) + (1.0 - smoothstep(0.004, 0.008, abs(r - 0.7)));
	color = mix(color, vec3(0.2, 0.18, 0.155), ring * worn * 0.7);
	color *= 1.0 - smoothstep(0.82, 1.0, r) * 0.45;
	// A soft pool of light in the middle of the court, a touch cool so that fur
	// reads warm on it, and darker stone toward the wall.
	vec3 pool = mix(vec3(1.42, 1.5, 1.62), vec3(1.29, 1.31, 1.41), smoothstep(0.25, 0.9, r));
	color *= mix(pool, vec3(1.0), bare);
	float shade = 0.0;
	for (int i = 0; i < 8; i++) {
		float apart = length(world.xz - spots[i].xy) / max(spots[i].z, 0.001);
		shade = max(shade, (1.0 - smoothstep(0.15, 1.0, apart)) * spots[i].w);
	}
	ALBEDO = light * color * (1.0 - 0.6 * shade);
	ROUGHNESS = 1.0;
}
