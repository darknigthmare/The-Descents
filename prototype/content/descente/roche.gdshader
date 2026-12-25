shader_type spatial;
// Rock of the caves and of the far side: strata, damp hollows, optional embers.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.4);
uniform float wet : hint_range(0.0, 1.0) = 0.4;
uniform float snow : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ember : source_color = vec3(0.0);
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

float relief(vec3 p) {
	float bands = noise(vec3(p.x * 0.6, p.y * 5.0, p.z * 0.6));
	return noise(p * 2.3) * 0.55 + noise(p * 7.0) * 0.28 + bands * 0.35 + noise(p * 19.0) * 0.10;
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 skin = texture(surface, place.zy * 0.45).rgb * w.x + texture(surface, place.xz * 0.45).rgb * w.y + texture(surface, place.xy * 0.45).rgb * w.z;
	float h = relief(place);
	float e = 0.035;
	vec3 slope = vec3(relief(place + vec3(e, 0, 0)), relief(place + vec3(0, e, 0)), relief(place + vec3(0, 0, e))) - h;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(slope - n * dot(slope, n), 0.0)).xyz * 4.2);
	float hollow = smoothstep(0.75, 0.35, h);
	vec3 col = skin * tint * 2.2 * mix(1.12, 0.62, hollow);
	col = mix(col, col * vec3(1.12, 1.04, 0.88), noise(place * 0.7));
	float damp = wet * smoothstep(0.35, 0.75, noise(place * 0.9 + 4.0));
	// Snow lies on what faces the sky, thicker in the hollows of the relief.
	float lying = snow * smoothstep(0.34, 0.66, n.y + (h - 0.6) * 0.35);
	vec3 drift = vec3(0.52, 0.57, 0.64) * (0.86 + 0.14 * noise(place * 1.7)) * mix(1.0, 0.80, noise(place * 0.35));
	ALBEDO = mix(col * mix(1.0, 0.70, damp) * COLOR.rgb, drift, lying);
	NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz), lying * 0.75));
	ROUGHNESS = mix(mix(0.95, 0.28, damp), 0.82, lying);
	SPECULAR = 0.4;
	float vein = smoothstep(0.022, 0.0, abs(noise(place * 1.1) - 0.5)) * smoothstep(0.45, 0.8, noise(place * 0.35 + 9.0));
	EMISSION = ember * vein * 1.3;
}
