shader_type spatial;
// Torn concrete: exposed aggregate on broken sides, plaster dust settled on top.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.6);
varying vec3 place;
varying vec3 facing;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * (NORMAL / vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz))));
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 skin = texture(surface, place.zy * 0.7).rgb * w.x + texture(surface, place.xz * 0.7).rgb * w.y + texture(surface, place.xy * 0.7).rgb * w.z;
	float broad = noise(place * 1.7);
	float grit = noise(place * 26.0);
	float stone = smoothstep(0.62, 0.80, noise(place * 38.0 + 7.0)) * (1.0 - abs(n.y));
	float dust = smoothstep(0.25, 0.85, n.y + (broad - 0.5) * 0.7);
	vec3 col = skin * tint * 2.1 * mix(0.80, 1.10, broad) * mix(0.78, 1.10, grit);
	col = mix(col, col * vec3(1.22, 1.18, 1.10), stone);
	col = mix(col, vec3(0.50, 0.47, 0.42), dust * 0.55);
	// Undersides and streaks stay wet and dark.
	col *= mix(1.0, 0.42, smoothstep(0.1, -0.9, n.y));
	col = mix(col, col * vec3(0.52, 0.44, 0.38), smoothstep(0.55, 0.95, noise(vec3(place.x * 4.0, place.y * 0.5, place.z * 4.0))) * 0.6);
	ALBEDO = col * COLOR.rgb;
	float e = 0.02;
	vec3 bump = vec3(noise((place + vec3(e, 0, 0)) * 21.0), noise((place + vec3(0, e, 0)) * 21.0), noise((place + vec3(0, 0, e)) * 21.0)) - noise(place * 21.0);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(bump - n * dot(bump, n), 0.0)).xyz * 0.9);
	ROUGHNESS = mix(0.93, 0.62, smoothstep(0.55, 0.8, broad) * (1.0 - dust));
	SPECULAR = 0.35;
}
