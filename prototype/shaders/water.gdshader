shader_type spatial;
render_mode cull_disabled, depth_draw_always;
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
// Tiling wind sea made by tools/generate_water_field.py: slopes, crests, foam lace.
uniform sampler2D swell : filter_linear_mipmap, repeat_enable;
// Chart of the coast from nacre_island.gd: bed height and distance to walls, in metres.
uniform sampler2D harbour : filter_linear, repeat_disable;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
uniform sampler2D scene_colour : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
#endif
uniform vec4 harbour_area = vec4(-305.0, -230.0, 595.0, 425.0);
// Each storey group of the two towers: centre and half size, for their reflection.
uniform vec3 chart_origin = vec3(0.0);
// The last ones ride on the part of Hespérie that settles and leans, around its hinge.
uniform vec3 tower_centre[13];
uniform vec3 tower_half[13];
uniform int leaning_from = 13;
uniform mat4 twin_pose = mat4(1.0);
varying float front_face;
varying float breaker;
varying float wake;
varying vec2 sea_xz;
varying float crest;
varying vec2 long_slope;
varying float open_water;
// Written by fragment() for light().
varying float shade;
varying float froth;
varying float map_reach;
varying vec3 world_position;

// Bed height and distance to the nearest wall. The shelf then drops away.
vec2 coast(vec2 at) {
	vec2 uv = (at - harbour_area.xy) / harbour_area.zw;
	vec2 chart = textureLod(harbour, clamp(uv, vec2(0.0), vec2(1.0)), 0.0).rg;
	float outline = length((at + 13.0) / vec2(236.0, 160.0)) + 0.05 * sin(at.x * 0.021 + at.y * 0.013) * cos(at.y * 0.034);
	chart.x -= 48.0 * smoothstep(0.98, 1.36, outline);
	return chart;
}

// Redistribute the existing water grid toward the island while retaining
// its exact far edges.
void vertex() {
	float wave_time = sunlit ? sun_clock : clock;
	float wind_front = sunlit ? 0.0 : front;
	vec2 ratio = clamp(VERTEX.xz / half_extent, vec2(-1.0), vec2(1.0));
	VERTEX.xz *= vec2(0.07) + 0.93 * ratio * ratio;
	sea_xz = VERTEX.xz;
	// The swell lies down over the shallows and inside the harbour.
	float still = MODEL_MATRIX[3].y - chart_origin.y + (prologue_sea ? low_water_offset : 0.0);
	vec2 bed = coast(sea_xz);
	open_water = smoothstep(0.5, 11.0, still - bed.x) * mix(0.45, 1.0, smoothstep(2.0, 12.0, bed.y));
	float amplitude = mix(0.55, 1.43, wind_front) * mix(0.18, 1.0, open_water);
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
	long_slope = gradient;
	crest = sin(a) * 0.66 + sin(b) * 0.34;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Slopes at several scales. Tiles slide by whole periods over the 200 pi second
// ocean clock, so the loop closes. Crossing layers keep the pattern from sliding.
vec3 wind_sea(vec2 at, float phase, float range) {
	vec4 a = texture(swell, at / 173.0 + phase * vec2(-19.0, -10.0));
	vec4 b = texture(swell, vec2(at.x * 0.80 - at.y * 0.60, at.x * 0.60 + at.y * 0.80) / 61.0 + phase * vec2(-43.0, 14.0));
	vec4 c = texture(swell, vec2(at.x * 0.92 + at.y * 0.39, at.y * 0.92 - at.x * 0.39) / 19.0 + phase * vec2(-88.0, -41.0));
	vec2 sb = (b.rg - 0.5) * 8.0;
	vec2 sc = (c.rg - 0.5) * 8.0;
	vec2 slope = (a.rg - 0.5) * 8.0 * 0.95;
	slope += 0.80 * vec2(sb.x * 0.80 + sb.y * 0.60, sb.y * 0.80 - sb.x * 0.60);
	slope += 0.62 * vec2(sc.x * 0.92 - sc.y * 0.39, sc.y * 0.92 + sc.x * 0.39) * (1.0 - smoothstep(60.0, 420.0, range));
	return vec3(slope, a.b * 0.36 + b.b * 0.38 + c.b * 0.26);
}

// The towers in the water: soft slab tests against their storey groups. This works
// on every renderer and does not vanish at the screen edge.
vec4 tower_reflection(vec3 from, vec3 ray, float rough) {
	vec3 inverse = 1.0 / (ray + vec3(equal(ray, vec3(0.0))) * 0.0001);
	float seen = 0.0;
	float level = from.y;
	float rise = ray.y;
	float nearest = 4000.0;
	for (int i = 0; i < 13; i++) {
		if (i == leaning_from) {
			from = (twin_pose * vec4(from, 1.0)).xyz;
			ray = mat3(twin_pose) * ray;
			inverse = 1.0 / (ray + vec3(equal(ray, vec3(0.0))) * 0.0001);
		}
		vec3 middle = (tower_centre[i] - from) * inverse;
		vec3 reach = abs(tower_half[i] * inverse);
		vec3 enter = middle - reach;
		vec3 leave = middle + reach;
		float start = max(max(enter.x, enter.y), enter.z);
		float end = min(min(leave.x, leave.y), leave.z);
		float blur = (3.0 + rough * 0.55 * max(start, 0.0));
		float hit = smoothstep(-blur, blur, end - max(start, 0.0)) * step(0.0, end);
		if (hit > 0.02 && start < nearest) {
			nearest = start;
		}
		seen = max(seen, hit);
	}
	float height = level + rise * nearest;
	float storeys = 0.5 + 0.5 * sin(height * 1.598);
	storeys = mix(0.5, storeys, exp(-nearest * (0.004 + rough * 0.02)));
	vec3 facade = sunlit ? vec3(0.15, 0.25, 0.29) : vec3(0.055, 0.095, 0.115);
	return vec4(facade * (0.72 + 0.56 * storeys), seen);
}

void fragment() {
	float wave_time = sunlit ? sun_clock : clock;
	float wind_front = sunlit ? 0.0 : front;
	float phase = wave_time / 628.3185307;
	float range = length(VERTEX);
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	vec2 chart = coast(sea_xz);
	float depth = max(world_position.y - chart_origin.y - chart.x, 0.0);

	vec3 wind = wind_sea(sea_xz, phase, range);
	float chop = (sunlit ? 0.075 : mix(0.105, 0.17, wind_front)) * mix(0.42, 1.0, open_water);
	float grazing = clamp(-view.y, 0.0, 1.0);
	// Slopes finer than a pixel turn into roughness instead of shimmering.
	float lost = smoothstep(90.0, 1500.0, range / (0.30 + grazing));
	vec2 slope = long_slope + wind.xy * chop * (1.0 - 0.55 * lost);
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));

	// Foam: breaking crests, wind streaks, the wash along the beaches and walls.
	vec3 field = texture(weather_field, sea_xz * vec2(0.0021, 0.0033) + vec2(phase, -phase)).rgb;
	float lace = texture(swell, sea_xz / 11.0 + phase * vec2(-41.0, -19.0)).a;
	lace = mix(lace, texture(swell, sea_xz.yx / 47.0 + phase * vec2(5.0, -9.0)).a, 0.50);
	float gusts = smoothstep(0.36, 0.66, field.g);
	float breaking = wind.z + 0.13 * crest - mix(0.76, 0.60, wind_front) + 0.11 * gusts;
	float whitecap = smoothstep(0.0, 0.17, breaking) * open_water * (sunlit ? 0.22 : 0.74);
	// Older foam drifts in lines along the wind.
	float lines = texture(swell, vec2(dot(sea_xz, vec2(0.88, 0.47)) / 390.0, dot(sea_xz, vec2(-0.47, 0.88)) / 47.0) + phase * vec2(-4.0, 1.0)).a;
	float windrow = smoothstep(0.52, 0.80, lines) * gusts * (0.05 + 0.85 * wind_front) * open_water;
	float tongue = 1.5 * smoothstep(0.25, 0.75, texture(weather_field, sea_xz * 0.019 + vec2(phase * 3.0, 0.0)).b) + 0.5 * wind.z;
	float wash = 0.5 + 0.5 * sin(depth * 3.1 - wave_time * 0.62 + field.g * 9.0 + sea_xz.x * 0.05);
	float beach = 0.82 * (1.0 - smoothstep(0.05, 0.22 + tongue * (0.95 + 0.7 * wind_front), depth)) + 0.85 * wash * wash * (1.0 - smoothstep(0.4, 1.2 + tongue, depth));
	float walls = (1.0 - smoothstep(0.4, 1.5 + tongue * (1.2 + 2.2 * wind_front), chart.y)) * smoothstep(0.0, 0.8, depth);
	// No ring over a block once the water has closed above its roof.
	walls *= smoothstep(-2.5, -0.5, chart.y) * (1.0 - smoothstep(9.0, 15.0, depth));
	float edges = clamp(max(beach, walls * 0.9), 0.0, 1.0);
	float foam = max(max(whitecap, windrow), edges * (sunlit ? 0.85 : 1.0));

	vec3 surface;
	vec3 absorb;
	if (sunlit) {
		surface = mix(vec3(0.004, 0.090, 0.165), vec3(0.030, 0.42, 0.43), exp(-depth * 0.060));
		absorb = vec3(0.42, 0.115, 0.105);
	} else {
		surface = mix(deep_color.rgb, crest_color.rgb, 0.05 + 0.10 * field.r + 0.16 * exp(-depth * 0.22));
		absorb = vec3(0.95, 0.62, 0.58);
	}
	if (prologue_sea && wave_progress > 0.0 && wave_progress < 1.0) {
		// Expose the green face below the white lip; broken vertical streams keep the
		// approaching wall legible against dark roofs and the horizontal wake.
		// Only the falling lip is white; its back stays dark water under torn streaks.
		float aerated = smoothstep(0.80, 1.02, breaker + (lace - 0.5) * 0.42 + (wind.z - 0.5) * 0.46) * mix(0.55, 1.0, clamp(front_face * 1.4, 0.0, 1.0));
		float streak = smoothstep(0.50, 0.86, texture(swell, sea_xz * vec2(0.031, 0.006) + phase * vec2(0.0, -9.0)).a);
		float rivulets = wake * smoothstep(0.38, 0.80, lace);
		surface = mix(surface, vec3(0.030, 0.165, 0.165), front_face * 0.72);
		foam = max(foam, clamp(aerated * 1.15 + rivulets * 0.42 + front_face * streak * 0.62, 0.0, 1.0));
	}
	// Thin foam opens into bubbles before it disappears.
	foam *= smoothstep(1.02 - foam, 1.42 - foam, lace + 0.22 * foam);
	foam = clamp(foam, 0.0, 0.96);
	froth = foam;
	shade = cloud_light(world_position);

	float rough = mix(sunlit ? 0.10 : 0.15, sunlit ? 0.27 : 0.36, lost) + 0.05 * wind_front;
	ROUGHNESS = mix(rough, 0.85, foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.36, 0.20, foam);
	ALBEDO = mix(surface, foam_color.rgb * vec3(1.16, 1.07, 1.08), foam);

	vec3 flat_up = normalize(mix(up, vec3(0.0, 1.0, 0.0), 0.35 + 0.3 * lost));
	vec3 bounce = reflect(view, flat_up);
	bounce.y = abs(bounce.y);
	if (range < 2600.0 && FRONT_FACING) {
		vec4 towers = tower_reflection(world_position - chart_origin, normalize(bounce), rough);
		RADIANCE = vec4(towers.rgb, towers.a * (1.0 - smoothstep(1500.0, 2600.0, range)));
	}

	// Light left after crossing the water twice; the bed itself stays visible below.
	float fresnel = 0.02 + 0.98 * pow(1.0 - clamp(dot(-view, up), 0.0, 1.0), 5.0);
	vec3 clear = exp(-absorb * depth * (1.0 + 1.0 / max(sqrt(1.0 - 0.56 * (1.0 - grazing * grazing)), 0.4)) * 0.8);
	float body = 1.0 - dot(clear, vec3(0.15, 0.55, 0.30));
	ALPHA = clamp(max(max(body, fresnel), foam), 0.0, 1.0) * smoothstep(0.0, 0.12, depth);
	if (sunlit) {
		// Focused light on the sand, displaced by the view through the surface.
		vec2 floor_at = sea_xz + view.xz / max(-view.y, 0.35) * depth * 0.7;
		float net = min(texture(swell, floor_at / 17.0 + phase * vec2(37.0, -29.0)).a, texture(swell, floor_at.yx / 21.0 + phase * vec2(-31.0, 23.0)).a);
		EMISSION = vec3(0.55, 0.72, 0.58) * clear * pow(net, 3.0) * 1.6 * shade * smoothstep(0.2, 1.2, depth) * (1.0 - foam) * (1.0 - smoothstep(150.0, 700.0, range));
	}
	if (!FRONT_FACING) {
		up = -up;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	// Sky fill. The filmic curve of the desktop renderers crushes the dark storm sea without it.
	float fill = 0.42;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	fill = sunlit ? 0.42 : 2.1;
#endif
	IRRADIANCE = vec4(haze_tint * fill, 1.0);
	map_reach = 1.0 - smoothstep(30.0, 70.0, range);
	float horizon = smoothstep(1300.0, 3050.0, range);
	ALBEDO *= 1.0 - horizon;
	SPECULAR *= 1.0 - horizon;
	shade *= 1.0 - horizon;
	EMISSION = mix(EMISSION, haze_tint, horizon);
	ALPHA = max(ALPHA, horizon);
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	if (range < 160.0 && FRONT_FACING && ALPHA < 0.995) {
		// Compose what lies below here, bent by the waves, instead of blending it straight.
		vec2 bend = (NORMAL.xy - (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xy) * 0.16 * min(depth, 2.5) / max(range * 0.12, 1.0);
		vec2 seen_at = clamp(SCREEN_UV + bend * (1.0 - smoothstep(110.0, 160.0, range)), vec2(0.001), vec2(0.999));
		vec4 below = INV_PROJECTION_MATRIX * vec4(seen_at * 2.0 - 1.0, texture(scene_depth, seen_at).r, 1.0);
		// A pile or hull in front of the surface must not smear into the water.
		if (below.z / below.w > VERTEX.z) {
			seen_at = SCREEN_UV;
		}
		float cover = ALPHA;
		ALBEDO *= cover;
		SPECULAR *= smoothstep(0.0, 0.12, depth);
		EMISSION = EMISSION * cover + texture(scene_colour, seen_at).rgb * (1.0 - cover);
		ALPHA = 1.0;
	}
#endif
}

void light() {
	// The shadow map ends close to the camera: let it fade before its edge is drawn.
	vec3 light = LIGHT_COLOR * mix(1.0, ATTENUATION, LIGHT_IS_DIRECTIONAL ? map_reach : 1.0) * shade;
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	// Raised water lets the low sun through on the side turned to the viewer.
	float through = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.45)), 0.0, 1.0), 3.0) * (0.35 + 0.65 * max(crest, 0.0) + front_face * 2.0);
	vec3 glow = vec3(0.10, 0.62, 0.50) * through * (1.0 - froth) * 0.55;
	DIFFUSE_LIGHT += light / PI * (mix(0.30 + 0.70 * facing, 0.18 + 0.82 * facing, froth) + glow);
	// Sun glitter. The cap keeps a rough distant sea from burning into one white disc.
	vec3 halfway = normalize(LIGHT + VIEW);
	float spread = ROUGHNESS * ROUGHNESS;
	float nh = clamp(dot(NORMAL, halfway), 0.0, 1.0);
	float lobe = nh * nh * (spread * spread - 1.0) + 1.0;
	float glint = spread * spread / (PI * lobe * lobe);
	float edge = 0.02 + 0.98 * pow(1.0 - clamp(dot(VIEW, halfway), 0.0, 1.0), 5.0);
	float mask = 0.25 / max(mix(facing, 1.0, 0.25) * mix(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.0, 0.25), 0.05);
	SPECULAR_LIGHT += light / PI * min(glint * edge * mask * facing, 3.2) * (1.0 - froth);
}
