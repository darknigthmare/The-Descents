// Salt, soot or slag dried on skin and cloth, in patches that crack.
uniform vec3 crust : source_color = vec3(0.8);
uniform float share = 0.0;
uniform float ember = 0.0;

float crust_grain(vec2 at) {
	at = fract(at * vec2(123.34, 456.21));
	at += dot(at, at + 45.32);
	return fract(at.x * at.y);
}

float crust_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(crust_grain(cell), crust_grain(cell + vec2(1.0, 0.0)), f.x), mix(crust_grain(cell + vec2(0.0, 1.0)), crust_grain(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// x: how much deposit; y: how close to a crack between two plates.
vec2 crust_at(vec2 uv) {
	float patches = 0.55 * crust_noise(uv * 9.0) + 0.3 * crust_noise(uv * 31.0) + 0.15 * crust_noise(uv * 120.0);
	float cover = smoothstep(0.72 - share * 0.6, 0.86 - share * 0.6, patches);
	vec2 at = uv * 95.0 + 2.2 * vec2(crust_noise(uv * 60.0), crust_noise(uv * 60.0 + 7.0));
	float first = 8.0;
	float second = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 cell = floor(at) + vec2(float(x), float(y));
			vec2 gap = cell + vec2(crust_grain(cell), crust_grain(cell + 17.0)) - at;
			float far = dot(gap, gap);
			second = far < first ? first : min(second, far);
			first = min(first, far);
		}
	}
	return vec2(cover, 1.0 - smoothstep(0.01, 0.10, sqrt(second) - sqrt(first)));
}
