shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
#include "res://shaders/nacre_cloud_shadow.gdshaderinc"

uniform vec4 deep_color : source_color = vec4(0.047, 0.146, 0.18, 1.0);
uniform vec4 crest_color : source_color = vec4(0.25, 0.39, 0.405, 1.0);
uniform vec4 foam_color : source_color = vec4(0.67, 0.76, 0.73, 1.0);
uniform float clock = 0.0;
uniform float front = 0.0;
uniform vec2 half_extent = vec2(3200.0);
uniform bool prologue_sea = false;
uniform bool sunlit = false;
uniform float sun_clock = 0.0;
uniform float wave_progress = 0.0;
uniform float wave_front_z = 420.0;
uniform float low_water_offset = -9.0;
// Set from the same metre values used to float the boats and channel marks.
uniform vec3 surge_profile;
uniform vec3 shelf_profile;
// Same colour as the distance fog, so the last wave meets the sky without an edge.
uniform vec3 haze_tint : source_color = vec3(0.322, 0.420, 0.463);
varying float front_face;
varying float breaker;
varying float wake;
varying vec2 sea_xz;
varying float crest;
varying vec3 world_position;

// Redistribute the existing water grid toward the island while retaining
// its exact far edges and triangle count.
void vertex() {
	float wave_time = sunlit ? sun_clock : clock;
	float wind_front = sunlit ? 0.0 : front;
	vec2 ratio = clamp(VERTEX.xz / half_extent, vec2(-1.0), vec2(1.0));
	VERTEX.xz *= vec2(0.07) + 0.93 * ratio * ratio;
	sea_xz = VERTEX.xz;
	float amplitude = mix(0.55, 1.43, wind_front);
	vec2 primary = vec2(0.044, 0.023);
	vec2 cross_sea = vec2(-0.021, 0.063);
	vec2 long_swell = vec2(0.018, -0.012);
	float a = dot(sea_xz, primary) + wave_time * 0.53;
	float b = dot(sea_xz, cross_sea) - wave_time * 0.34;
	float c = dot(sea_xz, long_swell) + wave_time * 0.23;
	VERTEX.y += amplitude * (0.74 * sin(a) + 0.37 * sin(b) + 0.22 * sin(c));
	vec2 gradient = amplitude * (0.74 * cos(a) * primary + 0.37 * cos(b) * cross_sea + 0.22 * cos(c) * long_swell);
	breaker = 0.0;
	wake = 0.0;
	front_face = 0.0;
	if (prologue_sea) {
		float front_curve = 8.0 * sin(sea_xz.x * 0.013) + 3.0 * sin(sea_xz.x * 0.043);
		float dist = sea_xz.y - wave_front_z - front_curve;
		float formed = smoothstep(0.0, 0.12, wave_progress);
		float behind = smoothstep(-16.0, 23.0, dist) * formed;
		float gain = formed * (1.0 - smoothstep(0.84, 1.0, wave_progress));
		float width = dist < 7.0 ? surge_profile.y : surge_profile.z;
		float norm = (dist - 7.0) / width;
		float shelf_t = clamp((abs(sea_xz.x) - shelf_profile.x) / (shelf_profile.y - shelf_profile.x), 0.0, 1.0);
		float shoaling = mix(1.0, shelf_profile.z, shelf_t * shelf_t * (3.0 - 2.0 * shelf_t));
		float profile = exp(-norm * norm) * gain;
		float shape = profile * shoaling;
		float base = mix(low_water_offset, 0.0, behind);
		float rise = low_water_offset + surge_profile.x - base;
		float settle = 1.0 - smoothstep(0.90, 1.0, wave_progress);
		VERTEX.y += (base + rise * shape) * settle;
		float edge = clamp((dist + 16.0) / 39.0, 0.0, 1.0);
		float base_slope = -low_water_offset * formed * 6.0 / 39.0 * edge * (1.0 - edge);
		float slope = (base_slope * (1.0 - shape) - 2.0 * norm * rise * shape / width) * settle;
		gradient += vec2(-0.104 * cos(sea_xz.x * 0.013) - 0.129 * cos(sea_xz.x * 0.043), 1.0) * slope;
		float lateral_slope = sign(sea_xz.x) * (shelf_profile.z - 1.0) * 6.0 * shelf_t * (1.0 - shelf_t) / (shelf_profile.y - shelf_profile.x);
		gradient.x += lateral_slope * profile * rise * settle;
		breaker = shape;
		front_face = shape * (1.0 - smoothstep(-4.0, 14.0, dist));
		wake = gain * smoothstep(-10.0, 12.0, dist) * (1.0 - smoothstep(44.0, 108.0, dist));
	}
	NORMAL = normalize(vec3(-gradient.x, 1.0, -gradient.y));
	crest = sin(a) * 0.66 + sin(b) * 0.34;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Two crossing sets of wind waves, read as slopes from the weather field.
vec2 ripple_slope(vec2 at, vec2 drift) {
	const float e = 0.012;
	vec2 slope = vec2(0.0);
	vec2 uv = at * vec2(0.021, 0.026) + drift * 2.0;
	float h = texture(weather_field, uv).g;
	slope += vec2(texture(weather_field, uv + vec2(e, 0.0)).g, texture(weather_field, uv + vec2(0.0, e)).g) - h;
	uv = vec2(at.x * 0.8 - at.y * 0.6, at.x * 0.6 + at.y * 0.8) * 0.071 - drift.yx * 3.0;
	h = texture(weather_field, uv).b;
	slope += 0.6 * (vec2(texture(weather_field, uv + vec2(e, 0.0)).b, texture(weather_field, uv + vec2(0.0, e)).b) - h);
	return slope;
}

void fragment() {
	float wave_time = sunlit ? sun_clock : clock;
	float wind_front = sunlit ? 0.0 : front;
	// All drifting offsets form closed orbits at the bounded ocean clock.
	vec2 drift = vec2(sin(wave_time * 0.01), cos(wave_time * 0.01)) * 0.21;
	vec2 texture_uv = sea_xz * vec2(0.009, 0.014);
	vec3 field = texture(weather_field, texture_uv + drift).rgb;
	float rib = sin(dot(sea_xz, vec2(0.25, 0.14)) + wave_time * 1.10 + field.r * 4.0);
	float whitecap = smoothstep(0.32, 0.80, crest) * smoothstep(0.42, 0.75, field.g + rib * 0.09);
	float windrows = smoothstep(0.80, 0.98, rib) * smoothstep(0.48, 0.84, field.g) * (0.08 + 0.27 * wind_front);
	float foam = clamp(whitecap * mix(0.10, 0.84, wind_front) + windrows, 0.0, 0.90);
	vec3 surface = mix(deep_color.rgb, crest_color.rgb, 0.12 + 0.25 * field.r + max(crest, 0.0) * 0.15);
	if (sunlit) {
		surface = mix(vec3(0.022, 0.22, 0.31), vec3(0.10, 0.49, 0.53), 0.25 + field.r * 0.55);
	}
	if (prologue_sea && wave_progress > 0.0 && wave_progress < 1.0) {
		// Expose the green face below the white lip; broken vertical streams keep the
		// approaching wall legible against dark roofs and the horizontal wake.
		float aerated = smoothstep(0.66, 0.93, breaker + (field.g - 0.5) * 0.30);
		float streak = smoothstep(0.57, 0.88, texture(weather_field, sea_xz * vec2(0.037, 0.007) + drift).g + 0.10 * rib);
		float rivulets = wake * smoothstep(0.43, 0.78, field.g + rib * 0.18);
		surface = mix(surface, vec3(0.065, 0.25, 0.255), front_face * 0.72);
		foam = max(foam, clamp(aerated * 0.91 + rivulets * 0.38 + front_face * streak * 0.59, 0.0, 0.98));
	}
	ALBEDO = mix(surface, mix(foam_color.rgb, vec3(0.84, 0.91, 0.86), breaker), foam);
	// Sub-pixel waves become roughness in the distance instead of shimmering.
	float range = length(VERTEX);
	float near_detail = 1.0 - smoothstep(120.0, 1500.0, range);
	vec2 slope = ripple_slope(sea_xz, drift) * 4.2 * (0.35 + 0.65 * near_detail);
	NORMAL_MAP = normalize(vec3(slope, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = sunlit ? 0.33 : 0.60 + wind_front * 0.27;
	ROUGHNESS = (sunlit ? 0.40 : (prologue_sea ? 0.41 : 0.26)) + 0.28 * foam + 0.06 * field.r + 0.16 * (1.0 - near_detail);
	METALLIC = sunlit ? 0.0 : 0.14;
	SPECULAR = sunlit ? 0.32 : (prologue_sea ? 0.38 : 0.58);
	ALBEDO *= cloud_light(world_position);
	float horizon = smoothstep(1300.0, 3050.0, range);
	ALBEDO *= 1.0 - horizon;
	METALLIC *= 1.0 - horizon;
	SPECULAR *= 1.0 - horizon;
	EMISSION = haze_tint * horizon;
}
