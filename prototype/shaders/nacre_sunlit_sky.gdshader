shader_type sky;
render_mode disable_fog;
uniform sampler2D weather_field : filter_linear_mipmap, repeat_enable;

void sky() {
	float altitude = max(EYEDIR.y, 0.0);
	vec3 cyan = mix(vec3(0.69, 0.86, 0.91), vec3(0.095, 0.41, 0.81), pow(altitude, 0.45));
	vec3 sun_direction = normalize(vec3(-0.73, 0.19, -0.66));
	vec2 uv = EYEDIR.xz / (altitude + 0.16) * vec2(0.16, 0.19) + vec2(0.72, 0.29);
	float bank = 0.72 * texture(weather_field, uv).r + 0.28 * texture(weather_field, 2.4 * uv).g;
	float cloud = smoothstep(0.64, 0.76, bank) * smoothstep(0.015, 0.15, altitude) * 0.70;
	vec3 summer_sky = mix(cyan, vec3(0.93, 0.95, 0.92), cloud);
	float angle = dot(EYEDIR, sun_direction);
	summer_sky += vec3(0.65, 0.45, 0.18) * pow(max(angle, 0.0), 125.0);
	summer_sky = mix(summer_sky, vec3(3.1, 2.7, 1.9), smoothstep(0.99990, 0.99996, angle));
	COLOR = summer_sky;
}
