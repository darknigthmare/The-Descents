shader_type spatial;
render_mode specular_schlick_ggx;
// Everything a figure wears, in one surface. Vertex alpha: 0 bare skin, 0.5
// woven cloth, 1 straps, boots and plates. Cloth folds and weaves; skin bleeds.
varying vec3 rest;
#include "res://shaders/skin_light.gdshaderinc"

void vertex() {
	rest = VERTEX;
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	vec3 colour = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		colour = mix(pow((colour + vec3(0.055)) / 1.055, vec3(2.4)), colour / 12.92, lessThan(colour, vec3(0.04045)));
	}
	float cloth = 1.0 - smoothstep(0.1, 0.4, abs(COLOR.a - 0.5));
	float skin = 1.0 - smoothstep(0.05, 0.2, COLOR.a);
	float range = -VERTEX.z;
	float close = 1.0 - smoothstep(1.5, 4.0, range);
	// Folds pull slantwise, tighter low on the body and at the joints.
	vec3 q = rest * vec3(15.0, 24.0, 15.0) + vec3(0.0, rest.x * 26.0 + rest.z * 12.0, 0.0);
	float fold = 1.0 - abs(noise(q) * 2.0 - 1.0);
	fold = fold * fold * 0.75 + noise(q * 0.45 + 5.0) * 0.6;
	float weave = sin(rest.x * 1500.0 + rest.z * 1500.0) * sin(rest.y * 1500.0);
	float wear = noise(rest * 23.0) * 0.6 + noise(rest * 71.0) * 0.4;
	float height = cloth * (fold * 0.0060 + weave * 0.00006 * (1.0 - smoothstep(0.5, 1.0, range))) + (1.0 - cloth) * (1.0 - skin) * noise(rest * 260.0) * 0.00022 * close;
	vec3 a = dFdx(VERTEX);
	vec3 b = dFdy(VERTEX);
	vec3 r = cross(b, NORMAL);
	vec3 s = cross(NORMAL, a);
	float det = dot(a, r);
	vec3 slope = sign(det) * (dFdx(height) * r + dFdy(height) * s);
	NORMAL = normalize(mix(NORMAL, normalize(abs(det) * NORMAL - slope), 1.0 - smoothstep(8.0, 16.0, range)));
	colour *= 1.0 + (1.0 - skin) * (wear - 0.5) * 0.22;
	// Hollows of the folds hold less light.
	AO = mix(1.0, mix(0.62, 1.0, smoothstep(0.15, 0.75, fold)), cloth);
	AO_LIGHT_AFFECT = 0.45;
	ALBEDO = colour;
	ROUGHNESS = mix(mix(0.50, 0.88, cloth), 0.52, skin);
	SPECULAR = mix(0.45, 0.25, cloth);
	SSS_STRENGTH = 0.22 * skin;
	flesh = skin;
	BACKLIGHT = vec3(0.16, 0.035, 0.018) * skin;
	// The nap of the cloth catches grazing light.
	RIM = mix(0.08, 0.35, cloth);
	RIM_TINT = 0.7;
}
