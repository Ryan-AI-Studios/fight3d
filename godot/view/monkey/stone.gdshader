shader_type spatial;
// The stone copy: plain grey stone over a finished fighter's meshes, with jade in
// thin cracks only. The painted texture gives it its cut-out shape and a little
// of its light and dark, so that a face and folds still read; the colour is gone.
render_mode ambient_light_disabled, specular_disabled, cull_disabled, alpha_to_coverage;

uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float relief = 0.0; // 1 where normal_tex is a relief map of slopes in red and green
uniform float tufts = 0.0; // 1 for fur: its tufts show only where the coat turns away
uniform vec3 stone : source_color = vec3(0.36, 0.38, 0.37);
uniform vec3 jade : source_color = vec3(0.2, 0.85, 0.6);
uniform vec3 sky : source_color = vec3(0.62, 0.61, 0.62);
uniform vec3 ground : source_color = vec3(0.42, 0.38, 0.36);
uniform float crumble = 0.0; // 0 whole, 1 all broken away

float lattice(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 at) {
	vec2 cell = floor(at), part = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	return mix(mix(lattice(cell), lattice(cell + vec2(1.0, 0.0)), part.x),
			mix(lattice(cell + vec2(0.0, 1.0)), lattice(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void fragment() {
	vec4 painted = texture(base_tex, UV);
	float alpha = painted.a;
	if (tufts > 0.5 && COLOR.b > 0.5) {
		alpha *= 1.0 - smoothstep(0.30, 0.55, abs(dot(normalize(NORMAL), VIEW)));
	}
	// It breaks away in pieces, not all at once.
	if (crumble > 0.0 && value_noise(UV * 24.0 + 7.0) < crumble * 1.05) {
		alpha = 0.0;
	}
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = 0.30;
	ALPHA_ANTIALIASING_EDGE = 0.35;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(base_tex, 0));
	if (relief > 0.5) {
		vec2 slope = texture(normal_tex, UV).rg * 2.0 - 1.0;
		NORMAL = normalize(NORMAL + normalize(TANGENT) * slope.x + normalize(BINORMAL) * slope.y);
	}
	float light = dot(painted.rgb, vec3(0.2126, 0.7152, 0.0722));
	float grain = value_noise(UV * 220.0) - 0.5;
	vec3 colour = stone * (0.7 + 1.1 * sqrt(light) * 0.6 + grain * 0.22);
	// A crack is where a slow noise crosses its middle: a thin winding line.
	float line = value_noise(UV * 7.0) + 0.5 * value_noise(UV * 19.0);
	float crack = 1.0 - smoothstep(0.0, max(fwidth(line) * 0.6, 0.006), abs(line - 0.75));
	crack *= smoothstep(0.62, 0.72, value_noise(UV * 4.0 + 3.0));
	ALBEDO = mix(colour, jade * 0.55, crack);
	ROUGHNESS = 0.85;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5;
	EMISSION = ALBEDO * mix(ground, sky, up) * 0.38 + jade * crack * 0.1;
}
