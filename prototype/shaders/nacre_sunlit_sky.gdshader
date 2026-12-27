shader_type sky;
uniform sampler2D weather_field : filter_linear_mipmap, repeat_enable;
uniform vec3 haze_tint : source_color = vec3(0.686, 0.851, 0.882);
uniform vec3 sun_direction = vec3(-0.728, 0.190, -0.658);
// The painted clouds serve reflections, or the background without the volume.
uniform bool flat_clouds = true;

// What the distance fog adds towards the sun, so sea and sky still meet.
uniform vec3 sun_glow = vec3(0.0);
uniform float exposure = 12.0;

const float GROUND = 6360e3;
const float TOP = 6420e3;
const vec3 AIR = vec3(5.8e-6, 13.5e-6, 33.1e-6);
const float HAZE = 11e-6;
// Light scattered more than once: it fills the sky away from the sun.
const vec3 REBOUND = vec3(0.017, 0.035, 0.066);
const vec2 SCALE = vec2(8000.0, 1200.0);

// Relative air crossed at a given height above the horizon (Kasten and Young).
float air_mass(float up) {
	return 1.0 / (up + 0.50572 * pow(max(degrees(asin(clamp(up, 0.0, 1.0))) + 6.07995, 1.0), -1.6364));
}

// Single scattering through the real thickness of the atmosphere. The sun does
// not move here: its own path only depends on the height of each sample.
vec3 scattering(vec3 ray, float mu) {
	float up = max(ray.y, 0.0);
	float b = GROUND * up;
	float reach = sqrt(b * b + TOP * TOP - GROUND * GROUND) - b;
	float to_sun = air_mass(max(sun_direction.y, 0.0));
	vec2 crossed = vec2(0.0);
	vec3 rayleigh = vec3(0.0);
	vec3 mie = vec3(0.0);
	vec3 fill = vec3(0.0);
	float before = 0.0;
	for (int i = 1; i <= 10; i++) {
		// Samples crowd near the ground, where the air is thick.
		float t = float(i) / 10.0;
		float far = reach * t * t;
		float at = 0.5 * (before + far);
		float height = sqrt(GROUND * GROUND + at * at + 2.0 * GROUND * at * up) - GROUND;
		vec2 density = exp(-height / SCALE) * (far - before);
		crossed += density * 0.5;
		vec2 path = crossed + exp(-height / SCALE) * SCALE * to_sun;
		vec3 left = exp(-(AIR * path.x + HAZE * 1.1 * path.y));
		fill += (density.x * AIR + density.y * HAZE) * exp(-(AIR * crossed.x + HAZE * 1.1 * crossed.y));
		rayleigh += density.x * left;
		mie += density.y * left;
		crossed += density * 0.5;
		before = far;
	}
	float g = 0.76;
	float forward = 0.0596831 * 2.0 * (1.0 - g * g) * (1.0 + mu * mu) / ((2.0 + g * g) * pow(1.0 + g * g - 2.0 * g * mu, 1.5));
	return exposure * (rayleigh * AIR * 0.0596831 * (1.0 + mu * mu) + mie * HAZE * forward * 0.3 + fill * REBOUND);
}

void sky() {
	float altitude = max(EYEDIR.y, 0.0);
	float mu = dot(EYEDIR, sun_direction);
	vec3 day = scattering(EYEDIR, mu);
	// Salt and moisture take the edge off the pure colour of dry air.
	day = mix(vec3(dot(day, vec3(0.25, 0.60, 0.15))), day, 0.74) + vec3(0.03, 0.07, 0.09);
	// The low sky stays under the white the film curve and the titles need.
	day *= mix(vec3(0.70, 0.74, 0.84), vec3(1.0), smoothstep(0.04, 0.55, altitude + 0.35 * max(mu - 0.4, 0.0)));
	// The last degrees are the marine haze the fog paints on the sea.
	vec3 rim = haze_tint + sun_glow * pow(max(mu, 0.0), 8.0);
	day = mix(rim, day, smoothstep(0.0, 0.12, altitude));
	if (flat_clouds || AT_CUBEMAP_PASS) {
		vec2 uv = EYEDIR.xz / (altitude + 0.16) * vec2(0.16, 0.19) + vec2(0.72, 0.29);
		float bank = 0.72 * texture(weather_field, uv).r + 0.28 * texture(weather_field, 2.4 * uv).g;
		float cloud = smoothstep(0.64, 0.76, bank) * smoothstep(0.015, 0.15, altitude) * 0.70;
		day = mix(day, vec3(0.93, 0.95, 0.92), cloud);
	}
	COLOR = mix(day, vec3(3.1, 2.7, 1.9), smoothstep(0.99990, 0.99996, mu));
}
