// A few small solid stones knocked off the floor. Each is one quad of the spark
// mesh, cut to a lopsided four-sided stone, on a fall worked out from the age.
// Opaque, so it costs nothing in overdraw. CUSTOM0: angle, speed, size, spin.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.36, 0.33, 0.3, 1.0);
uniform float age = 0.0;
uniform float life = 0.6;
// Which way over the floor the blow drives.
uniform vec3 drive = vec3(1.0, 0.0, 0.0);
// The part of the mesh's quads that are drawn.
uniform float share = 0.1;

varying float salt;

void vertex() {
	float time = age * life;
	vec3 side = vec3(-drive.z, 0.0, drive.x);
	vec3 run = drive * (0.5 + 1.6 * CUSTOM0.y) + side * (CUSTOM0.x - 0.5) * 2.4;
	float rise = 1.4 + 1.8 * CUSTOM0.w;
	float high = rise * time - 4.9 * time * time;
	// It stays where it comes down.
	float landed = rise / 4.9;
	vec3 at = MODEL_MATRIX[3].xyz + run * min(time, landed) + vec3(0.0, max(high, 0.0) + 0.02, 0.0);
	float wide = (CUSTOM0.z > 1.0 - share ? 0.03 + 0.045 * hash(CUSTOM0.x * 37.0) : 0.0)
			* (1.0 - smoothstep(0.75, 1.0, age));
	float turn = CUSTOM0.w * PI2 + min(time, landed) * (CUSTOM0.x - 0.5) * 30.0;
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	salt = CUSTOM0.x;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(corner * wide * 2.0, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (abs(p.x) * (0.8 + 0.5 * hash(salt * 11.0 + step(0.0, p.x))) + abs(p.y) * (1.0 + hash(salt * 7.0)) > 1.0) {
		discard;
	}
	// One lit face and one shaded.
	ALBEDO = color.rgb * (p.x * 0.6 + p.y * -0.8 > 0.0 ? 1.35 : 0.65);
}
