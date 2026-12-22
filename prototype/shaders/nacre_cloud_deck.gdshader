shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://shaders/nacre_clouds.gdshaderinc"

// Ray-marched cloud layer. The dome follows the camera and only bounds the
// pixels to shade: each ray crosses the same slab, fixed over the island.
uniform sampler2D weather_field : filter_linear_mipmap, repeat_enable;
uniform sampler3D cloud_noise : filter_linear, repeat_enable;
uniform vec3 sun_direction = vec3(0.37, 0.62, 0.69);
uniform vec3 sun_light : source_color = vec3(0.62, 0.67, 0.71);
uniform vec3 sky_light : source_color = vec3(0.42, 0.49, 0.54);
uniform vec3 haze_tint : source_color = vec3(0.322, 0.420, 0.463);
uniform float sun_power = 1.5;
uniform float front = 0.0;
uniform float geometry_front = 0.0;
uniform bool fair_weather = false;
uniform vec2 drift = vec2(0.0);
uniform float flash = 0.0;
uniform vec2 flash_at = vec2(0.0);
uniform int march_steps = 40;
const float DOME_RADIUS = 1150.0;
varying vec3 ray;

void vertex() {
	ray = VERTEX;
	VERTEX = (VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + VERTEX * DOME_RADIUS, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

// Cumulus are flat below and rounded above; the squall fills the whole slab.
float cloud_density(vec3 p, float cover, bool fine, float folds) {
	vec3 q = p + vec3(drift.x, 0.0, drift.y) * 5200.0;
	float shape = textureLod(cloud_noise, q * 0.00125, 0.0).r;
	// Hanging folds break the level base under the thicker parts.
	float h = (p.y - CLOUD_BASE + (shape - 0.62) * folds * cover) / (CLOUD_TOP - CLOUD_BASE);
	float crown = mix(0.18, fair_weather ? 0.62 : 0.98, cover);
	float profile = smoothstep(0.0, 0.07, h) * (1.0 - smoothstep(crown * 0.45, crown, h));
	float d = cover * profile - (1.0 - shape) * 0.62;
	if (fine && d > -0.05) {
		// Two sizes of rounded billows erode the edges in every direction.
		float puff = textureLod(cloud_noise, q * 0.0037, 0.0).r * 0.64 + textureLod(cloud_noise, q.zxy * 0.0113, 0.0).r * 0.36;
		d -= (1.0 - puff) * 0.30 * (1.0 - 0.45 * cover);
	}
	// Long strides use a slightly larger cloud, so thin edges are not skipped.
	return clamp((d + (fine ? 0.0 : 0.05)) * 2.6, 0.0, 1.0);
}

float phase_hg(float mu, float g) {
	return (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * mu, 1.5);
}

void fragment() {
	vec3 dir = normalize(ray);
	if (dir.y < 0.012) {
		discard;
	}
	vec3 eye = CAMERA_POSITION_WORLD;
	float near = max(CLOUD_BASE - eye.y, 0.0) / dir.y;
	float far = min((CLOUD_TOP - eye.y) / dir.y, near + 2800.0);
	float reach = 1.0 - smoothstep(5200.0, 15000.0, near);
	if (reach <= 0.0 || far <= near) {
		discard;
	}
	float coarse = (far - near) / float(march_steps) * 1.4;
	// Interleaved gradient noise replaces banding by a fine, stable grain.
	float jitter = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	float mu = dot(dir, sun_direction);
	float scatter = mix(phase_hg(mu, -0.15), phase_hg(mu, 0.62), fair_weather ? 0.42 : 0.18);
	vec3 glow = vec3(0.0);
	float clear = 1.0;
	float travelled = near;
	// Fade the repeating folds before their tiles line up on the horizon.
	float folds = 260.0 * (1.0 - smoothstep(900.0, 3400.0, near));
	float empty = 9.0;
	// Long strides cross clear air. On entering a cloud, step back and shorten.
	for (int i = 0; i < march_steps * 2; i++) {
		bool inside = empty < 4.0;
		float stride = inside ? coarse * 0.3 : coarse;
		if (travelled > far) {
			break;
		}
		vec3 p = eye + dir * (travelled + jitter * coarse * 0.3);
		float cover = cloud_cover(weather_field, p.xz, drift, geometry_front, fair_weather);
		float d = cover < 0.02 ? 0.0 : cloud_density(p, cover, inside, folds);
		if (d <= 0.002) {
			empty += 1.0;
			travelled += stride;
			continue;
		}
		empty = 0.0;
		if (!inside) {
			travelled = max(near, travelled - coarse * 0.7);
			continue;
		}
		// Three widening taps toward the sun give the cloud its own shadow.
		float shade = 0.0;
		float reach_sun = 34.0;
		for (int j = 0; j < 3; j++) {
			shade += cloud_density(p + sun_direction * reach_sun, cover, false, folds) * reach_sun;
			reach_sun *= 2.3;
		}
		float direct = max(exp(-shade * 0.017), (fair_weather ? 0.42 : 0.16) * exp(-shade * 0.0042));
		float powder = 1.0 - 0.55 * exp(-d * 7.0);
		float h = clamp((p.y - CLOUD_BASE) / (CLOUD_TOP - CLOUD_BASE), 0.0, 1.0);
		// Skylight comes from above: one tap darkens the folds of the base.
		float roof = cloud_density(p + vec3(0.0, 75.0, 0.0), cover, false, folds);
		vec3 light = sun_light * sun_power * direct * scatter * powder;
		if (fair_weather) {
			light += sky_light * mix(0.55, 1.0, sqrt(h)) * (1.0 - 0.72 * roof);
		} else {
			// Under a deep storm the base is darkest; broad rolls keep their relief.
			float roll = textureLod(cloud_noise, (p + vec3(drift.x, 0.0, drift.y) * 5200.0) * 0.00046, 0.0).r;
			float relief = smoothstep(0.38, 0.82, roll);
			light += sky_light * mix(0.42, 1.25, h * h + 0.55 * relief * (1.0 - h)) * (1.0 - 0.45 * roof) * mix(1.25, 0.95, front);
		}
		vec2 strike = (p.xz - flash_at) / 900.0;
		light += vec3(1.7, 2.0, 2.5) * flash * exp(-dot(strike, strike));
		float kept = exp(-d * stride * 0.016);
		glow += clear * (1.0 - kept) * light;
		clear *= kept;
		if (clear < 0.02) {
			break;
		}
		travelled += stride;
	}
	float amount = 1.0 - clear;
	if (amount < 0.003) {
		discard;
	}
	// Distant towers of cloud take the colour of the same marine haze.
	float veil = 1.0 - exp(-near * 0.00017);
	ALBEDO = mix(glow / amount, haze_tint, veil * 0.86);
	ALPHA = amount * reach;
}
