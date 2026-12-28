// The rim and its marker stones: dark, and fading into the mist with distance.
shader_type spatial;
render_mode specular_disabled;

uniform vec3 mist_color = vec3(0.2);

void fragment() {
	ALBEDO = vec3(0.022, 0.02, 0.02);
	ROUGHNESS = 1.0;
	// VERTEX is seen from the camera, so its length is the distance.
	FOG = vec4(mist_color, smoothstep(7.0, 17.0, length(VERTEX)) * 0.45);
}
