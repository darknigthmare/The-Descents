shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Skin, lips, eyes and hair share one surface; the vertex alpha says how much
// of it is skin. Light bleeds red past the terminator and through thin parts,
// in both renderers; Forward+ adds its own screen-space scattering.
uniform float pores = 0.5;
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

float grain(vec3 p) {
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
	float skin = COLOR.a;
	float close = 1.0 - smoothstep(1.2, 3.5, -VERTEX.z);
	float mottle = grain(rest * 62.0) * 0.6 + grain(rest * 190.0) * 0.4 - 0.5;
	// Blood under the surface: uneven, warmer where the skin is thin.
	colour *= 1.0 + skin * mottle * vec3(0.05, 0.11, 0.12);
	float strand = grain(vec3(rest.x * 900.0, rest.y * 40.0, rest.z * 900.0)) - 0.5;
	colour *= 1.0 + (1.0 - skin) * strand * 0.45 * close;
	if (close > 0.0) {
		float h = grain(rest * 620.0) * skin * 0.00016 * pores + grain(vec3(rest.x * 900.0, rest.y * 40.0, rest.z * 900.0)) * (1.0 - skin) * 0.00012;
		vec3 a = dFdx(VERTEX);
		vec3 b = dFdy(VERTEX);
		vec3 r = cross(b, NORMAL);
		vec3 s = cross(NORMAL, a);
		float det = dot(a, r);
		vec3 slope = sign(det) * (dFdx(h) * r + dFdy(h) * s);
		NORMAL = normalize(mix(NORMAL, normalize(abs(det) * NORMAL - slope), close));
	}
	ALBEDO = colour;
	ROUGHNESS = mix(0.56, 0.50 + mottle * 0.10, skin);
	SPECULAR = mix(0.30, 0.36, skin);
	SSS_STRENGTH = 0.22 * skin;
	flesh = skin;
	BACKLIGHT = vec3(0.16, 0.035, 0.018) * skin;
	// Down on the cheek catches grazing light.
	RIM = 0.12 * skin;
	RIM_TINT = 0.6;
}
