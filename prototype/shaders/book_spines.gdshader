shader_type spatial;

// One block of the shelves reads as a row of separate volumes, in metres.
varying vec3 at;
varying vec3 side;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL));
}

float hash(float n) {
	return fract(sin(n * 91.73) * 4375.85);
}

void fragment() {
	float along = at.x / 0.052;
	float row = floor(at.y / 0.38) * 17.0 + floor(at.z / 0.8) * 5.0;
	// Pairs share an uneven boundary, so the volumes differ in thickness.
	float pair = floor(along * 0.5);
	float split = 0.34 + 0.32 * hash(pair + row);
	float place = fract(along * 0.5);
	float second = step(split, place);
	float book = pair * 2.0 + second + row * 31.0;
	float width = mix(split, 1.0 - split, second);
	float across = (place - second * split) / width;
	float fine = 1.0 - smoothstep(0.35, 1.1, fwidth(along));
	float spine = step(0.6, side.z);
	float pick = hash(book + 3.0);
	vec3 cloth = pick < 0.22 ? vec3(0.23, 0.055, 0.045) : pick < 0.42 ? vec3(0.045, 0.085, 0.13)
		: pick < 0.60 ? vec3(0.055, 0.105, 0.075) : pick < 0.78 ? vec3(0.30, 0.22, 0.13) : vec3(0.42, 0.38, 0.29);
	cloth *= 0.65 + 0.6 * hash(book + 11.0);
	cloth = mix(vec3(0.17, 0.13, 0.095), cloth, max(fine, 0.35));
	// Rounded back, dark joint, gilt bands and pale page tops.
	float joint = smoothstep(0.0, 0.13, across) * smoothstep(1.0, 0.87, across);
	float gilt = step(0.55, hash(book + 5.0)) * (step(abs(fract(at.y * 11.0) - 0.5), 0.045));
	cloth = mix(cloth, vec3(0.52, 0.37, 0.15), gilt * fine * spine * 0.7);
	ALBEDO = mix(cloth, vec3(0.44, 0.40, 0.31) * (0.8 + 0.2 * hash(floor(along * 12.0))), step(0.6, side.y));
	ALBEDO *= mix(1.0, 0.28 + 0.72 * joint, fine * spine);
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
	if (spine > 0.5) {
		vec3 bent = vec3((across - 0.5) * 1.1 * fine, 0.0, sign((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).z));
		NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	}
}
