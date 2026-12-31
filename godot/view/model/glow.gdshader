// The soft glow of Energy round a finished fighter: swollen copies, each wider
// and fainter, drawn only where neither the fighter's own mask nor a nearer copy
// drew, so that parts laid over each other do not add up. Uneven, licking, and
// stronger near the hand that charges. REF is the fighter's stencil number,
// written in when loaded.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;
stencil_mode read, write, compare_not_equal, REF;

uniform vec4 line : source_color = vec4(0.1, 0.24, 0.8, 1.0);
// How far this copy reaches, in pixels on a 1080p screen, and how much of the
// color it lays.
uniform float width = 8.0;
uniform float amount = 0.3;
// The charging hand in the world, and 1 while one charges, else 0.
uniform vec3 hand;
uniform float held = 0.0;
// Below 1 in an Ultimate's scene.
uniform float show = 1.0;
// The least drawn width of the blade in pixels, on the sword only: as its own
// shader widens it.
uniform float blade_px = 0.0;
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
varying float keep;
varying float near;

void vertex() {
	keep = COLOR.a;
	float depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	float per_px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	if (blade_px > 0.0 && COLOR.g < 0.5) {
		VERTEX.x *= clamp(0.5 * blade_px * per_px / 0.0030, 1.0, 5.0);
	}
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 from = place - hand;
	near = held * exp(-dot(from, from) * 9.0);
	// Licks running upward: the copies share them, so they stay one in the next.
	float lick = sin(place.y * 23.0 - TIME * 9.0 + sin(place.x * 13.0 + place.z * 9.0) * 2.5)
			* sin(place.x * 17.0 + place.y * 7.0 - TIME * 4.0);
	float reach = width * (1.0 + 0.6 * lick + near);
	VERTEX += NORMAL * min(per_px * reach * VIEWPORT_SIZE.y / 1080.0, 0.09) * COLOR.a;
}

void fragment() {
	if (keep < 0.02 || texture(base_tex, UV).a < 0.4) {
		discard;
	}
	ALBEDO = line.rgb * (1.35 + near);
	ALPHA = clamp(amount * (1.0 + near) * show, 0.0, 1.0);
}
