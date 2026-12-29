shader_type spatial;
// The stone copy: one pale grey stone over a finished fighter's meshes, with jade
// only where the fighter's own cracks are painted. The painted texture gives it its
// cut-out shape and a little of its light and dark, so that a face and folds still
// read; the colour is gone. A staff grows as staff.gdshader has it grow.
render_mode ambient_light_disabled, specular_disabled, cull_disabled, alpha_to_coverage;

uniform sampler2D base_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float relief = 0.0; // 1 where normal_tex is a relief map: slopes in red and green
uniform float jade_mask = 0.0; // 1 where its blue is where the painted jade is
uniform float tufts = 0.0; // 1 for fur: its tufts show only where the coat turns away
uniform float detail = 1.0; // how much of the painting's light and dark is kept
uniform float grow_up = 0.0;
uniform float grow_down = 0.0;
// A jade grey as light as a plain one, so that the copy stands apart from the
// warm floor by its hue: lighter would add to the flashing.
uniform vec3 stone : source_color = vec3(0.345, 0.387, 0.385);
uniform vec3 jade : source_color = vec3(0.08, 0.62, 0.44);
uniform vec3 sky : source_color = vec3(0.62);
uniform vec3 ground : source_color = vec3(0.40);
uniform float crumble = 0.0; // 0 whole, 1 all broken away
// How much lighter the faces turned up are, from this height in the world.
uniform float top = 0.0;
uniform float top_from = 0.0;

float lattice(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 at) {
	vec2 cell = floor(at), part = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	return mix(mix(lattice(cell), lattice(cell + vec2(1.0, 0.0)), part.x),
			mix(lattice(cell + vec2(0.0, 1.0)), lattice(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void vertex() {
	VERTEX.y += COLOR.g * grow_up - COLOR.b * grow_down;
}

void fragment() {
	vec4 painted = texture(base_tex, UV);
	bool tuft = tufts > 0.5 && COLOR.b > 0.5;
	float alpha = painted.a;
	if (tuft) {
		alpha *= 1.0 - smoothstep(0.30, 0.55, abs(dot(normalize(NORMAL), VIEW)));
	}
	if (crumble > 0.0 && value_noise(UV * 9.0 + 7.0) < crumble * 1.05) {
		alpha = 0.0;
	}
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = 0.30;
	ALPHA_ANTIALIASING_EDGE = 0.35;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(base_tex, 0));
	// Taken before the relief: a crack seen edge on would draw a line down an outline.
	float facing = abs(dot(normalize(NORMAL), VIEW));
	vec3 map = texture(normal_tex, UV).rgb;
	if (relief > 0.5) {
		vec2 slope = map.rg * 2.0 - 1.0;
		NORMAL = normalize(NORMAL + normalize(TANGENT) * slope.x + normalize(BINORMAL) * slope.y);
	}
	float light = dot(painted.rgb, vec3(0.2126, 0.7152, 0.0722));
	float grain = value_noise(UV * 220.0) - 0.5;
	vec3 colour = stone * (0.9 + detail * (0.26 * sqrt(light) - 0.08 + grain * 0.16));
	float crack = 0.0;
	if (jade_mask > 0.5 && !tuft) {
		crack = smoothstep(0.2, 0.55, map.b) * smoothstep(0.25, 0.55, facing);
	}
	ALBEDO = mix(colour, jade * 0.7, crack);
	ROUGHNESS = 0.9;
	float rise = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float height = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
	// As if light fell on it from above, so that it stands out from the floor.
	ALBEDO *= 1.0 + top * smoothstep(-0.15, 0.65, rise) * smoothstep(top_from, top_from + 0.15, height) * (1.0 - crack);
	float up = rise * 0.5 + 0.5;
	EMISSION = ALBEDO * mix(ground, sky, up) * 0.38 + jade * crack * 0.22;
}
