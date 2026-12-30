// Everything that bends or tints the whole picture: the heavy-hit ripple, the
// ultimate's draining of color and the Ultimate's dimming, and the single bright or dark impact frame. It
// runs before the other effects, so those keep their full color on top.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 centre = vec2(0.5);
uniform float ripple_age = 1.0;
uniform float ripple_power = 0.0;
uniform float drain = 0.0;
uniform float dim = 0.0;
uniform vec4 keep : source_color = vec4(0.1, 0.3, 1.0, 1.0);
uniform float flash = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 hue_of(vec3 c) {
	float high = max(c.r, max(c.g, c.b));
	float low = min(c.r, min(c.g, c.b));
	return (c - vec3(low)) / max(high - low, 0.0001);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	vec2 offset = (uv - centre) * vec2(aspect, 1.0);
	float r = length(offset);
	float split = 0.0;
	if (ripple_power > 0.0 && ripple_age < 1.0) {
		float front = ripple_age * 0.55;
		float off = (r - front) * 16.0;
		float band = exp(-off * off) * (1.0 - ripple_age);
		uv -= offset / max(r, 0.001) / vec2(aspect, 1.0) * band * ripple_power * 0.028;
		split = band * ripple_power * 0.004;
	}
	vec3 c = texture(screen, uv).rgb;
	if (split > 0.0) {
		c.r = texture(screen, uv + vec2(split, 0.0)).r;
		c.b = texture(screen, uv - vec2(split, 0.0)).b;
	}
	if (drain > 0.0) {
		float grey = dot(c, vec3(0.2126, 0.7152, 0.0722));
		float high = max(c.r, max(c.g, c.b));
		float chroma = (high - min(c.r, min(c.g, c.b))) / max(high, 0.0001);
		float same = 1.0 - smoothstep(0.25, 0.7, distance(hue_of(c), hue_of(keep.rgb)));
		same *= smoothstep(0.35, 0.6, chroma);
		// Grey is pushed toward ink: darker shadows, a little paper in the lights.
		float ink = mix(grey * 0.45, grey * 1.05, smoothstep(0.02, 0.35, grey));
		// Blue and white: cold navy in the dark, pale blue-white in the light,
		// with a trace of what is warm, so that skin stays skin.
		vec3 toned = mix(vec3(0.004, 0.016, 0.07), vec3(0.74, 0.86, 1.0), clamp(ink / 0.82, 0.0, 1.0));
		float warm = smoothstep(0.03, 0.3, (c.r - c.b) / max(c.r, 0.001));
		toned = mix(toned, c * vec3(1.15, 1.0, 0.92), warm * 0.55);
		vec3 drained = mix(toned, c * 1.25, same);
		vec2 v = uv - vec2(0.5);
		drained *= 1.0 - smoothstep(0.25, 0.75, length(v)) * 0.7;
		c = mix(c, drained, drain);
	}
	c *= 1.0 - dim;
	c = mix(c, flash_color.rgb, flash);
	ALBEDO = c;
	ALPHA = 1.0;
}
