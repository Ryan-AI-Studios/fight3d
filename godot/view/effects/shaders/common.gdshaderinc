// Shared by the effect shaders. Colors above 1.0 are what the glow picks up;
// fighters, floor and sky stay below the threshold.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;

const float PI2 = 6.28318530718;

// Camera-facing quad of `size` meters, turned by `turn` and pulled `lift` meters
// toward the camera so a hit is not buried in the body it lands on.
mat4 billboard(mat4 view, mat4 inv_view, mat4 model, vec2 size, float turn, float lift) {
	vec3 origin = model[3].xyz;
	vec3 toward = normalize(inv_view[3].xyz - origin);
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

// Premultiplied layering: paint `over` on top of `under`.
vec4 paint(vec4 under, vec3 color, float alpha) {
	return vec4(color * alpha + under.rgb * (1.0 - alpha), alpha + under.a * (1.0 - alpha));
}

// Pure light: adds without covering.
vec4 light_add(vec4 under, vec3 color, float amount) {
	return vec4(under.rgb + color * amount, under.a);
}
