// A fighter's colors by heat, 1 at a core and 0 at an edge: near black, deep,
// his own, pale, white. The bright end is wide and the dark a narrow rim.
vec3 heat_ramp(vec3 own, float heat, float power, float white) {
	vec3 ink = own * 0.015 + vec3(0.002);
	vec3 deep = own * own * 0.45;
	vec3 pale = mix(own, vec3(1.0), 0.65 * white) * (1.15 + 0.35 * power);
	vec3 hot = mix(own * 1.5, vec3(1.0) * (1.15 + 0.55 * power), white);
	vec3 c = mix(ink, deep, smoothstep(0.03, 0.09, heat));
	c = mix(c, own * (1.0 + 0.5 * power), smoothstep(0.1, 0.2, heat));
	c = mix(c, pale, smoothstep(0.3, 0.42, heat));
	return mix(c, hot, smoothstep(0.5, 0.62, heat));
}
