// The Final Stroke over the whole finished picture: the dimming round the two
// while it is offered, then the line of the cut, the picture torn along it with
// its halves slid apart, and ink pouring from the gap.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
// Where the two fighters are, in screen UV.
uniform vec2 one = vec2(0.4, 0.6);
uniform vec2 two = vec2(0.6, 0.6);
uniform float dim = 0.0;
// How far down the line has been cut, how far the halves are apart, how far the
// ink has spread from the gap, and a flat cover of ink over everything.
uniform float cut = 0.0;
uniform float open = 0.0;
uniform float spread = 0.0;
uniform float cover = 0.0;
uniform vec3 ink : source_color = vec3(0.035, 0.045, 0.085);
uniform vec3 paper : source_color = vec3(0.86, 0.83, 0.76);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

float rough(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.7) * 0.3 + noise(p * 7.1) * 0.15;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float line = mix(0.53, 0.47, uv.y) + (rough(vec2(uv.y * 38.0, 1.0)) - 0.5) * 0.022
			* clamp(open * 60.0, 0.0, 1.0);
	float away = uv.x - line;
	float side = sign(away);
	float gap = open * 0.5;
	vec2 at = uv;
	// Each half slides out from the line, one a little down and one up.
	at -= vec2(side * gap, side * gap * 0.7);
	vec3 color = texture(screen, at).rgb;
	if (dim > 0.0) {
		vec2 wide = vec2(aspect, 1.0);
		vec2 along = (two - one) * wide;
		vec2 from = (uv - one) * wide;
		float part = clamp(dot(from, along) / max(dot(along, along), 0.0001), 0.0, 1.0);
		float far = length(from - along * part);
		color *= 1.0 - dim * smoothstep(0.16, 0.5, far);
	}
	float out_of = abs(away) - gap;
	if (open > 0.0) {
		// The torn edge shows the paper's white, unevenly.
		float torn = 0.006 * (0.4 + rough(uv * vec2(90.0, 140.0)));
		color = mix(color, paper, step(out_of, torn) * step(0.0, out_of));
		color *= 1.0 - 0.45 * (1.0 - smoothstep(torn, torn + 0.02, out_of)) * step(torn, out_of);
	}
	float wet = 0.0;
	if (open > 0.0) {
		float run = rough(vec2(uv.x * 9.0, uv.y * 5.0 - spread * 3.0));
		float reach = spread * spread * 0.85;
		wet = step(out_of, 0.0);
		if (spread > 0.0) {
			wet = max(wet, smoothstep(0.015, -0.015, out_of - reach * (0.45 + run * 1.3)));
		}
	}
	color = mix(color, ink * (0.8 + 0.5 * rough(uv * vec2(7.0, 3.0))), wet);
	// The cut itself: one thin pale line, drawn from the top down.
	if (cut > 0.0 && open == 0.0 && uv.y < cut) {
		float thin = 1.6 * SCREEN_PIXEL_SIZE.x;
		color = mix(color, paper, 1.0 - smoothstep(thin * 0.6, thin * 1.6, abs(away)));
	}
	color = mix(color, ink, cover);
	COLOR = vec4(color, 1.0);
}
