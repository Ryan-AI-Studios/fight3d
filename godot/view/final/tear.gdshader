// The Final Stroke over the whole finished picture: the dimming round the two
// while it is offered, then the line of the cut, the picture torn along it with
// one half slid down and the other up and aside, and ink pouring from the gap.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
// The scene's last picture, over which the ink closes as it ends.
uniform sampler2D still : source_color, filter_linear, repeat_disable;
uniform float frozen = 0.0;
// Where the two fighters are, in screen UV.
uniform vec2 one = vec2(0.4, 0.6);
uniform vec2 two = vec2(0.6, 0.6);
uniform float dim = 0.0;
// How far down the line has been cut, how far the halves have slid, how far the
// ink has spread from the gap, and a flat cover of ink over everything.
uniform float cut = 0.0;
uniform float open = 0.0;
uniform float spread = 0.0;
uniform float cover = 0.0;
uniform vec3 ink : source_color = vec3(0.035, 0.045, 0.085);
uniform vec3 paper : source_color = vec3(0.89, 0.86, 0.79);
// How much of the white is kept: less with reduced flash, where the moving edges
// are bright against the ink.
uniform float white = 1.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

// Each octave is turned, so that no grid shows.
float rough(vec2 p) {
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float out_of = noise(p) * 0.55;
	p = turn * p * 2.3;
	out_of += noise(p) * 0.3;
	p = turn * p * 2.1;
	return out_of + noise(p) * 0.15;
}

// Where the line crosses this height: straight as it is cut, ragged once torn.
float line(float y, float torn) {
	float ragged = (noise(vec2(y * 9.0, 1.3)) - 0.5) * 0.034
			+ (noise(vec2(y * 41.0, 5.1)) - 0.5) * 0.012
			+ (noise(vec2(y * 170.0, 9.7)) - 0.5) * 0.004;
	return mix(0.53, 0.47, y) + ragged * torn;
}

// How far into the picture its torn upper or lower edge reaches, at x.
float ragged(float x, float seed) {
	return noise(vec2(x * 17.0, seed)) * 0.014 + noise(vec2(x * 80.0, seed + 2.0)) * 0.005;
}

// The white fibre a torn edge shows, as wide as it is at this height.
float fibre(vec2 at, float seed) {
	float wide = 0.0015 + 0.009 * pow(noise(vec2(at.y * 13.0, seed)), 2.0);
	return wide * (0.45 + 1.1 * noise(vec2(at.x * 420.0, at.y * 130.0 + seed)));
}

// The offer's dimming: all but what lies round the two and between them.
vec3 dimmed(vec3 color, vec2 uv, float aspect) {
	vec2 wide = vec2(aspect, 1.0);
	vec2 along = (two - one) * wide;
	vec2 from = (uv - one) * wide;
	float part = clamp(dot(from, along) / max(dot(along, along), 0.0001), 0.0, 1.0);
	float far = length(from - along * part);
	return color * (1.0 - dim * smoothstep(0.16, 0.5, far));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec3 color = frozen > 0.0 ? texture(still, uv).rgb : texture(screen, uv).rgb;
	if (dim > 0.0) {
		color = dimmed(color, uv, aspect);
	}
	float wet = 0.0;
	if (open > 0.0) {
		float torn = clamp(open * 8.0, 0.0, 1.0);
		// The left half slides down; the right, which lies over it, up and aside.
		// Most of the gap is the edges drawing back over a picture that stays
		// put: carried along with them, it would change brighter and darker at
		// once all over, which counts as flashing.
		vec2 low = uv - vec2(-0.003, 0.036) * open;
		vec2 high = uv - vec2(0.012, -0.028) * open;
		float back = 0.025 * open;
		float in_low = line(low.y, torn) - low.x - back;
		float in_high = high.x - line(high.y, torn) - back;
		// The upper half's edge, seen a little lower: where its shadow falls.
		vec2 cast_from = high - vec2(-0.008, 0.016);
		float shadow = smoothstep(-0.022, 0.006, cast_from.x - line(cast_from.y, torn) - back) * 0.6 * torn;
		vec3 shade = ink;
		bool gap = false;
		if (in_high >= 0.0) {
			shade = texture(screen, high).rgb;
			// Its lower end slid into view: torn as well, not ruled.
			float foot = 1.0 - high.y - ragged(high.x, 29.0) * torn;
			if (foot < 0.0) {
				shade = ink;
			} else if (foot < fibre(high.yx, 31.0) * 0.6 * torn) {
				shade = paper * white * 0.7;
			}
			float edge = fibre(high, 3.0) * torn;
			if (in_high < edge && foot >= 0.0) {
				shade = paper * white * (0.86 + 0.2 * noise(high * vec2(260.0, 340.0)));
			}
		} else {
			if (in_low >= 0.0) {
				shade = texture(screen, low).rgb;
				float head = low.y - ragged(low.x, 37.0) * torn;
				if (head < 0.0) {
					shade = ink;
				} else if (head < fibre(low.yx, 41.0) * 0.6 * torn) {
					shade = paper * white * 0.7;
				}
				if (in_low < fibre(low, 17.0) * 0.55 * torn && head >= 0.0) {
					shade = paper * white * (0.7 + 0.2 * noise(low * vec2(280.0, 300.0)));
				}
			} else {
				gap = true;
			}
			shade *= 1.0 - shadow;
		}
		color = shade;
		if (spread > 0.0) {
			// Heavy out of the gap from the top, running down and out, with runs
			// falling ahead of the rest.
			vec2 p = vec2(uv.x * aspect, uv.y);
			float away = abs(uv.x - line(uv.y, 0.0)) * aspect;
			float brush = (rough(p * 3.2 + vec2(0.0, -spread * 1.6)) - 0.5) * 0.3
					+ (rough(p * 11.0 + vec2(4.0, -spread * 3.0)) - 0.5) * 0.08;
			float run = pow(noise(vec2(p.x * 9.0, 2.0)), 3.0) * 0.55;
			float head = spread * (2.1 + run) - away - 0.05;
			float wide = spread * 1.3 - 0.02;
			float dist = max(uv.y - head - brush * 0.7, away - wide - brush * min(spread * 4.0, 1.0));
			float soft = max(fwidth(dist), 0.004);
			wet = 1.0 - smoothstep(-soft, soft, dist);
			// The dry brush beyond the edge.
			float dry = (1.0 - smoothstep(0.0, 0.05, dist)) * smoothstep(0.45, 0.75, rough(p * vec2(34.0, 9.0)));
			wet = max(wet, dry * 0.75);
		}
		if (gap) {
			wet = max(wet, smoothstep(-0.05, 0.05, spread * 5.0 - uv.y));
		}
	}
	vec3 dark = ink * (0.8 + 0.5 * rough(uv * vec2(5.0, 3.0)));
	color = mix(color, dark, wet);
	// The cut itself: one thin pale line, drawn from the top down.
	if (cut > 0.0 && open == 0.0 && uv.y < cut) {
		float thin = 1.6 * SCREEN_PIXEL_SIZE.x;
		color = mix(color, paper * white, 1.0 - smoothstep(thin * 0.6, thin * 1.6, abs(uv.x - line(uv.y, 0.0))));
	}
	color = mix(color, dark, cover);
	COLOR = vec4(color, 1.0);
}
