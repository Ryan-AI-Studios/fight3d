// A glowing line in the player's color round a finished model and its sword: an
// inverted hull, its width in screen pixels. Vertex color alpha sets the width
// and, on a sword, green marks the blade. The base picture's alpha cuts torn
// cloth, so the line follows the torn edge.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 line : source_color = vec4(0.1, 0.24, 0.8, 1.0);
uniform float glow = 1.3;
// Width in pixels on a 1080p screen.
uniform float width = 1.1;
// The least drawn width of the blade in pixels, on the sword only: as its own
// shader widens it, or the line would sink into it.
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
	ALBEDO = line.rgb * glow;
}
