// Shared by the effect shaders. Colors above 1.0 are what the glow picks up;
// fighters, floor and sky stay below the threshold.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

const float PI2 = 6.28318530718;

// Camera-facing quad of `size` meters, turned by `turn` and pulled `lift` meters
// toward the camera so a hit is not buried in the body it lands on.
mat4 billboard(mat4 view, mat4 inv_view, mat4 model, vec2 size, float turn, float lift) {
	vec3 origin = model[3].xyz;
	vec3 to_eye = inv_view[3].xyz - origin;
	vec3 toward = to_eye / max(length(to_eye), 0.001);
	vec3 right = inv_view[0].xyz;
	vec3 up = inv_view[1].xyz;
	vec3 x = right * cos(turn) + up * sin(turn);
	vec3 y = -right * sin(turn) + up * cos(turn);
	return view * mat4(vec4(x * size.x, 0.0), vec4(y * size.y, 0.0),
			vec4(inv_view[2].xyz, 0.0), vec4(origin + toward * lift, 1.0));
}

float hash(float n) {
	return fract(sin(n * 91.3458) * 47453.5453);
}

// 0 at the floor, 1 from about 26 cm above it, so that an upright layer never
// ends on the floor's own straight line. The noise makes the edge uneven.
float above_floor(vec3 view_pos, mat4 inv_view) {
	vec3 world = (inv_view * vec4(view_pos, 1.0)).xyz;
	float uneven = (texture(noise, world.xz * 1.1 + world.y).r - 0.5) * 0.22;
	return smoothstep(0.03, 0.26, world.y + uneven);
}

// Premultiplied layering: paint `over` on top of `under`.
vec4 paint(vec4 under, vec3 color, float alpha) {
	return vec4(color * alpha + under.rgb * (1.0 - alpha), alpha + under.a * (1.0 - alpha));
}

// Pure light: adds without covering.
vec4 light_add(vec4 under, vec3 color, float amount) {
	return vec4(under.rgb + color * amount, under.a);
}

// A big contact opens over the one who was hit, so their outline reads again.
// hole_low and hole_high are the ends of their upper body in the world.
uniform float hole = 0.0;
uniform vec3 hole_low;
uniform vec3 hole_high;
uniform float hole_radius = 0.36;

// 1 where the layer shows, falling to 0 over the body as the hole opens.
float open_mask(vec3 view_pos, mat4 view) {
	if (hole <= 0.0) {
		return 1.0;
	}
	vec3 a = (view * vec4(hole_low, 1.0)).xyz;
	vec3 b = (view * vec4(hole_high, 1.0)).xyz;
	// An end beside or behind the camera has no place on screen to open over.
	if (a.z > -0.05 || b.z > -0.05) {
		return 1.0;
	}
	// Both ends are slid along the line of sight to this fragment's depth.
	vec2 pa = a.xy * (view_pos.z / a.z);
	vec2 ab = b.xy * (view_pos.z / b.z) - pa;
	float t = clamp(dot(view_pos.xy - pa, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	// One over depth runs evenly along a line on screen, so this is the depth at t.
	float inverse_depth = mix(1.0 / a.z, 1.0 / b.z, t);
	float d = length(view_pos.xy - pa - ab * t) / max(view_pos.z * inverse_depth, 0.001);
	// Torn by noise, so the edge reads as drawn and not as a circle cut out.
	d += (texture(noise, view_pos.xy * 1.4).r - 0.5) * 0.5;
	return 1.0 - hole * (1.0 - smoothstep(hole_radius * 0.75, hole_radius * 1.25, d));
}
