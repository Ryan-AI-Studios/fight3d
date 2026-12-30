// One light setup for all three fighter styles. Each style only sets the
// STYLE_* constants below and then includes this file.
//
// Inputs, the same names in every style:
//   base_tex    base color
//   packed_tex  red: shadow bias (0.5 neutral, higher falls into shadow sooner),
//               green: shine, blue: energy glow
//   signature   the fighter's signature color
//   energy      0 to 1, lights the blue areas
//   COLOR.a     outline thickness (see outline.gdshader)
render_mode ambient_light_disabled, specular_disabled;

const float LIT_LIMIT = 1.05;

uniform sampler2D base_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D packed_tex : hint_default_transparent, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 signature : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform float energy : hint_range(0.0, 1.0) = 0.0;

varying vec3 model_pos;
// The packed map's bias and shine, handed to light(). The engine's own
// METALLIC would darken the base color, so it is not used.
varying float shadow_bias;
varying float shine;

void vertex() {
	model_pos = VERTEX;
}

void fragment() {
	vec4 base = texture(base_tex, UV);
	vec4 packed = texture(packed_tex, UV);
	ALBEDO = base.rgb;
	// With no map at all the alpha is 0, and the bias stays neutral.
	shadow_bias = (mix(0.5, packed.r, packed.a) - 0.5) * 2.0;
	shine = packed.g;
	float lit = packed.b * energy;
	// The signature color, with white only where energy is nearly full.
	EMISSION = (signature.rgb * 2.6 + vec3(pow(energy, 4.0) * 0.8)) * lit;
}

void light() {
	float n = dot(NORMAL, LIGHT);
	// Shadow-map noise on large flat faces is squeezed out by the narrow step.
	float cast_shadow = smoothstep(0.35, 0.65, ATTENUATION);
	float rim_edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Broad strokes only: fine grain would speckle a large flat face.
	vec3 brush = texture(grain, model_pos.xy * 0.45 + model_pos.zy * 0.25).rgb;
	vec3 color;
	if (LIGHT_IS_DIRECTIONAL) {
		float step_at = STYLE_THRESHOLD + shadow_bias;
		float soft = STYLE_SOFTNESS + fwidth(n);
		float wobble = (brush.r - 0.5) * STYLE_BRUSH;
		float lit = smoothstep(step_at - soft, step_at + soft, n + wobble) * cast_shadow;
		color = mix(STYLE_SHADOW, vec3(1.0), lit) * STYLE_EXPOSURE;
#ifdef STYLE_PAINTED
		float half_tone = smoothstep(0.35, 0.9, n + wobble) * cast_shadow;
		color *= mix(vec3(0.88, 0.9, 0.94), vec3(1.08, 1.05, 1.0), half_tone);
#endif
#ifdef STYLE_INKED
		// A second, deeper ink step with hatching along its edge.
		float deep = 1.0 - smoothstep(step_at - 0.42 - soft, step_at - 0.42 + soft, n + wobble * 2.0);
		// Hatching only in a narrow band just inside the shadow.
		float lines = (model_pos.y * 0.8 + model_pos.x * 0.55) * 30.0;
		float hatch = smoothstep(0.5 - max(fwidth(lines), 0.001), 0.5 + max(fwidth(lines), 0.001), abs(fract(lines) - 0.5) * 2.0);
		float band = (1.0 - lit) * smoothstep(step_at - 0.2, step_at - 0.04, n);
		color *= 1.0 - deep * 0.75 - band * hatch * 0.35;
#endif
		// A rim on the side the light comes from, clean or soft by style.
		float rim = smoothstep(STYLE_RIM - STYLE_RIM_SOFT, STYLE_RIM + STYLE_RIM_SOFT, rim_edge)
				* smoothstep(-0.25, 0.35, n);
		vec3 body = color + rim * STYLE_RIM_COLOR / max(ALBEDO, vec3(0.12)) * 0.22 * cast_shadow;
		// Rim and shine may brighten only up to LIT_LIMIT, so skin and cloth
		// never cross the glow threshold.
		body = min(body, vec3(LIT_LIMIT) / max(ALBEDO, vec3(0.001)));
		DIFFUSE_LIGHT += body;
		vec3 halfway = LIGHT + VIEW;
		vec3 h = halfway / max(length(halfway), 0.001);
		float gloss = pow(clamp(dot(NORMAL, h), 0.0, 1.0), STYLE_GLOSS);
#ifdef STYLE_PAINTED
		// Silk: a long soft band that follows the surface up and down.
		float silk = pow(clamp(1.0 - abs(dot(NORMAL, h) - 0.9) * 7.0, 0.0, 1.0), 2.0);
		gloss = gloss * 0.6 + silk * (0.35 + brush.r * 0.5);
#else
		gloss = smoothstep(0.45, 0.55, gloss);
#endif
		SPECULAR_LIGHT += min(STYLE_SHINE_COLOR * gloss * shine * 0.45 * cast_shadow,
				max(vec3(LIT_LIMIT) - ALBEDO * body, vec3(0.0)));
	} else {
		// Light thrown by hits: a flat colored edge, never a blown-out face.
		float facing = smoothstep(0.0, 0.25, n);
		float edge = 0.25 + 0.75 * smoothstep(0.35, 0.65, rim_edge);
		color = LIGHT_COLOR / 3.14159 * min(ATTENUATION, 1.0) * facing * edge;
		DIFFUSE_LIGHT += min(color, vec3(0.8));
		// A narrow rim in the light's own color, which dark cloth would swallow.
		SPECULAR_LIGHT += min(color * smoothstep(0.55, 0.7, rim_edge) * 0.3, vec3(0.45));
	}
}
