// Inverted hull with a width measured in screen pixels, so it follows skinned
// meshes and keeps its weight at any distance, within limits. COLOR.a scales it.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

uniform vec4 ink : source_color = vec4(0.02, 0.02, 0.04, 1.0);
// Width in pixels on a 1080p screen, at reference_distance meters.
uniform float width = 2.2;
uniform float reference_distance = 6.5;
uniform float nearest = 0.6;
uniform float farthest = 1.6;
// How much the line swells and thins along its length, for a brushed line.
uniform float variation = 0.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 normal = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec2 out_dir = (PROJECTION_MATRIX * vec4(normal, 0.0)).xy * VIEWPORT_SIZE;
	out_dir /= max(length(out_dir), 0.0001);
	float scale = clamp(reference_distance / max(clip.w, 0.001), nearest, farthest);
	float wobble = sin(VERTEX.y * 31.0 + VERTEX.x * 17.0) * sin(VERTEX.z * 23.0 - VERTEX.y * 11.0);
	// Heavier underneath, as a brush would draw it.
	// Never below nothing, or the hull would turn inside out.
	float weight = max(0.0, 1.0 + variation * (wobble * 0.7 - out_dir.y * 0.6));
	float pixels = width * scale * weight * COLOR.a * VIEWPORT_SIZE.y / 1080.0;
	clip.xy += out_dir * pixels * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
	// No shadow map may see the hull, or a body shadows itself and casts a fat
	// shadow. Every corner on one point leaves no triangle to draw.
	if (IN_SHADOW_PASS) {
		POSITION = vec4(0.0, 0.0, 0.0, 1.0);
	}
}

void fragment() {
	ALBEDO = ink.rgb;
}
