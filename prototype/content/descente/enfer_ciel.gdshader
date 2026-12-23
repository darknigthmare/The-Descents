shader_type sky;
// The far side has a ceiling of slow ash and a horizon that burns by itself.
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float layers(vec2 p) {
	return noise(p) * 0.5 + noise(p * 2.1 + 3.0) * 0.27 + noise(p * 4.3 + 7.0) * 0.15 + noise(p * 9.1) * 0.08;
}

void sky() {
	float up = EYEDIR.y;
	vec2 p = EYEDIR.xz / (abs(up) + 0.16);
	float ash = layers(p * 1.3 + vec2(TIME * 0.008, 0.0));
	float torn = smoothstep(0.42, 0.72, layers(p * 0.7 - vec2(TIME * 0.004, 2.0)));
	vec3 deep = mix(vec3(0.030, 0.014, 0.016), vec3(0.150, 0.052, 0.034), ash);
	vec3 fire = mix(vec3(0.62, 0.15, 0.04), vec3(1.05, 0.44, 0.13), ash);
	float line = exp(-abs(up) * 7.0);
	COLOR = mix(deep + fire * torn * 0.16, fire * 0.62, line * (0.55 + 0.45 * noise(vec2(atan(EYEDIR.x, EYEDIR.z) * 3.0, 0.0))));
	COLOR = mix(COLOR, vec3(0.055, 0.022, 0.020), smoothstep(0.02, -0.25, up));
}
