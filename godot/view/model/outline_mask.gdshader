// Marks in the stencil every pixel a fighter covers, so that its outline keeps to
// the outside. It adds nothing to the picture.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add, fog_disabled;
stencil_mode write, compare_always, REF;

uniform float blade_px = 0.0;
uniform sampler2D base_tex : source_color, filter_linear_mipmap;

void vertex() {
	if (blade_px > 0.0 && COLOR.g < 0.5) {
		float depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
		float per_px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		VERTEX.x *= clamp(0.5 * blade_px * per_px / 0.0030, 1.0, 5.0);
	}
}

void fragment() {
	if (texture(base_tex, UV).a < 0.4) {
		discard;
	}
	ALBEDO = vec3(0.0);
}
