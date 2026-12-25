shader_type spatial;
render_mode cull_back;
#include "res://shaders/nacre_cloud_shadow.gdshaderinc"

uniform float sea_level_y;
uniform vec3 chart_origin = vec3(0.0);
uniform float tide_offset = 0.0;
varying vec3 surface_pos;
varying vec3 surface_up;
varying float height_above_water;

void vertex() {
	// World space, so the scattered rocks continue the grain of the ground.
	surface_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - chart_origin;
	surface_up = MODEL_NORMAL_MATRIX * NORMAL;
	height_above_water = surface_pos.y - sea_level_y - tide_offset;
}

// Height of the fine relief: strata on the cliffs, tussocks on the slopes.
float relief(vec2 at, float level, float cliff) {
	float tussock = texture(weather_field, at * 0.047).g * 0.62 + texture(weather_field, at.yx * 0.19).b * 0.38;
	float strata = texture(weather_field, vec2(level * 0.058 + at.x * 0.016, (at.x + at.y) * 0.021 + level * 0.012)).r * 0.6
		+ texture(weather_field, vec2(level * 0.19 - at.y * 0.05, (at.x - at.y) * 0.094)).g * 0.4;
	return mix(tussock, strata, cliff);
}

void fragment() {
	vec3 p = surface_pos;
	vec3 up = normalize(surface_up);
	float range = length(VERTEX);
	vec3 broad = texture(weather_field, p.xz * 0.0071).rgb;
	vec3 fine = texture(weather_field, p.xz * 0.083).rgb;
	float cliff = 1.0 - smoothstep(0.60, 0.82, up.y + (broad.g - 0.5) * 0.24);
	float sand = 1.0 - smoothstep(1.4, 5.6, p.y - sea_level_y + 8.2 - 6.5 * smoothstep(88.0, 122.0, p.z) + (fine.r - 0.5) * 2.6);
	float here = relief(p.xz, p.y, cliff);
	float grass = (1.0 - cliff) * (1.0 - sand);

	vec3 ground = COLOR.rgb;
	ground *= mix(vec3(1.0), mix(vec3(0.62, 0.72, 0.50), vec3(1.30, 1.22, 0.92), smoothstep(0.28, 0.72, here * 0.65 + broad.b * 0.35)), grass);
	vec3 bare = mix(vec3(0.120, 0.122, 0.118), vec3(0.36, 0.335, 0.285), smoothstep(0.24, 0.76, here));
	ground = mix(ground, bare, cliff * 0.80);
	// Dry paths and scree break the green where the noise runs thin.
	ground = mix(ground, vec3(0.34, 0.30, 0.22), grass * smoothstep(0.60, 0.74, broad.r + (fine.g - 0.5) * 0.3) * 0.62);
	ground = mix(ground, vec3(0.56, 0.49, 0.36) * (0.86 + 0.28 * fine.b), sand * (1.0 - 0.7 * cliff));

	// The last wave leaves a dark, smooth band above the waterline.
	float wet_edge = 1.0 - smoothstep(0.35, 1.8 + 2.4 * broad.g, height_above_water);
	ALBEDO = ground * (1.0 - 0.42 * wet_edge);
	ALBEDO *= (1.0 - 0.26 * wetness) * cloud_light(p + chart_origin);
	ROUGHNESS = mix(0.90, 0.42, max(wet_edge * 0.8, wetness * 0.75));
	SPECULAR = 0.34;

	float detail = 1.0 - smoothstep(180.0, 700.0, range);
	const float STEP = 0.45;
	vec3 bumped = up;
	if (detail > 0.0) {
		vec2 tilt = vec2(relief(p.xz + vec2(STEP, 0.0), p.y, cliff), relief(p.xz + vec2(0.0, STEP), p.y, cliff)) - here;
		bumped -= vec3(tilt.x, (relief(p.xz, p.y + STEP, cliff) - here) * cliff, tilt.y) / STEP * mix(1.3, 0.14, sand) * detail;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
	AO = mix(1.0, 0.55 + 0.75 * here, (1.0 - sand) * 0.8);
	AO_LIGHT_AFFECT = 0.25;
}
