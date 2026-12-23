shader_type sky;
// A winter morning above a pass: three ridges, high thin cloud, low sun.
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float layers(vec2 p) { return noise(p) * 0.5 + noise(p * 2.1 + 3.0) * 0.27 + noise(p * 4.3 + 7.0) * 0.15 + noise(p * 9.1) * 0.08; }
// Ridge height all around: sampled on a circle, so it closes on itself.
float ridge(vec2 round, float scale, float seed) {
	float h = 0.0, w = 0.5, s = scale;
	for (int i = 0; i < 5; i++) {
		h += w * (1.0 - abs(noise(round * s + seed) * 2.0 - 1.0));
		w *= 0.5; s *= 2.07; seed += 11.3;
	}
	return h;
}
void sky() {
	float up = EYEDIR.y;
	vec2 round = normalize(EYEDIR.xz + 1e-5);
	vec3 sun = normalize(vec3(-0.45, 0.53, 0.72));
	float near_sun = max(dot(EYEDIR, sun), 0.0);
	vec3 air = mix(vec3(0.62, 0.71, 0.80), vec3(0.16, 0.30, 0.50), smoothstep(0.0, 0.65, up));
	air += vec3(1.0, 0.80, 0.55) * (pow(near_sun, 10.0) * 0.30 + pow(near_sun, 900.0) * 6.0);
	vec2 p = EYEDIR.xz / (max(up, 0.0) + 0.18);
	float cloud = smoothstep(0.42, 0.78, layers(p * vec2(0.8, 1.7) + vec2(TIME * 0.006, 0.0)));
	air = mix(air, vec3(0.86, 0.89, 0.93) + vec3(0.25, 0.16, 0.06) * pow(near_sun, 4.0), cloud * 0.75 * smoothstep(0.0, 0.2, up));
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float top = mix(0.34, 0.12, k * 0.5) * ridge(round, 2.2 + k * 1.1, 4.0 + k * 19.0) + 0.03 - k * 0.01;
		if (up < top) {
			float deep = (top - up) / 0.3;
			float light = 0.55 + 0.45 * noise(round * 38.0 + vec2(up * 60.0, k));
			float cap = smoothstep(0.75, 0.05, deep + (noise(round * 60.0 + up * 25.0) - 0.5) * 0.7);
			vec3 stone = mix(vec3(0.22, 0.26, 0.32), vec3(0.76, 0.83, 0.92) * light, cap);
			air = mix(stone, vec3(0.62, 0.71, 0.80), 0.55 - k * 0.2);
		}
	}
	COLOR = mix(air, vec3(0.60, 0.67, 0.75), smoothstep(0.03, -0.05, up)) * 0.92;
}
