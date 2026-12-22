shader_type sky;
uniform sampler2D weather_field : filter_linear_mipmap, repeat_enable;
uniform vec3 haze_tint : source_color = vec3(0.686, 0.851, 0.882);
uniform vec3 sun_direction = vec3(-0.728, 0.190, -0.658);
// The painted clouds serve reflections, or the background without the volume.
uniform bool flat_clouds = true;

void sky() {
	float altitude = max(EYEDIR.y, 0.0);
	float mu = dot(EYEDIR, sun_direction);
	// Air mass grows towards the horizon: blue overhead, bright marine haze below.
	float air_mass = 1.0 / (altitude + 0.09);
	vec3 rayleigh = vec3(0.085, 0.285, 0.66) * (0.72 + 0.28 * mu * mu);
	float veil = 1.0 - exp(-air_mass * 0.135);
	veil = mix(max((veil - 0.1165) / 0.660, 0.0), 1.0, 1.0 - smoothstep(0.0, 0.045, altitude));
	vec3 day = mix(rayleigh, haze_tint, veil);
	// Forward scattering warms the haze around the low sun.
	float halo = pow(max(mu, 0.0), 9.0) * 0.20 + pow(max(mu, 0.0), 140.0) * 0.75;
	day += vec3(1.0, 0.72, 0.38) * halo * smoothstep(-0.02, 0.10, EYEDIR.y);
	if (flat_clouds || AT_CUBEMAP_PASS) {
		vec2 uv = EYEDIR.xz / (altitude + 0.16) * vec2(0.16, 0.19) + vec2(0.72, 0.29);
		float bank = 0.72 * texture(weather_field, uv).r + 0.28 * texture(weather_field, 2.4 * uv).g;
		float cloud = smoothstep(0.64, 0.76, bank) * smoothstep(0.015, 0.15, altitude) * 0.70;
		day = mix(day, vec3(0.93, 0.95, 0.92), cloud);
	}
	COLOR = mix(day, vec3(3.1, 2.7, 1.9), smoothstep(0.99990, 0.99996, mu));
}
