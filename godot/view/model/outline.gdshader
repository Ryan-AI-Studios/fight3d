// A thin soft line in the player's color round the outside of a finished fighter:
// an inverted hull drawn only where the fighter's own mask did not draw, so no
// pleat, wrap or armor edge inside the figure gets a line. REF is the fighter's
// stencil number, written in when loaded.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;
stencil_mode read, compare_not_equal, REF;

uniform vec4 line : source_color = vec4(0.1, 0.24, 0.8, 1.0);
// 0 to 1: faint in play, full while the fighter uses Energy.
uniform float strength = 0.35;
// Width in pixels on a 1080p screen.
uniform float width = 1.8;
// The least drawn width of the blade in pixels, on the sword only: as its own
// shader widens it.
uniform float blade_px = 0.0;
uniform sampler2D base_tex : source_color, filter_linear_mipmap;
varying float keep;

void vertex() {
	keep = COLOR.a;
	float depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	float per_px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	if (blade_px > 0.0 && COLOR.g < 0.5) {
		VERTEX.x *= clamp(0.5 * blade_px * per_px / 0.0030, 1.0, 5.0);
	}
	VERTEX += NORMAL * min(per_px * width * VIEWPORT_SIZE.y / 1080.0, 0.012) * COLOR.a;
}

void fragment() {
	if (keep < 0.02 || texture(base_tex, UV).a < 0.4) {
		discard;
	}
	ALBEDO = line.rgb * (1.0 + 0.4 * strength);
	ALPHA = strength;
}
