shader_type sky;
render_mode disable_fog;

// The high deck is static. Only the lower, spatial cloud layer follows the wind.
uniform vec3 horizon_tint : source_color = vec3(0.322, 0.420, 0.463);
uniform vec3 zenith_tint : source_color = vec3(0.135, 0.216, 0.282);
uniform vec3 cloud_shadow : source_color = vec3(0.235, 0.296, 0.337);
uniform vec3 cloud_edge : source_color = vec3(0.468, 0.504, 0.513);
uniform sampler2D weather_field : filter_linear_mipmap, repeat_enable;

uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_panorama = false;
uniform float panorama_heading = 0.0;

void sky() {
	float elevation = max(EYEDIR.y, 0.0);
	vec3 sky_color = mix(horizon_tint, zenith_tint, sqrt(elevation));
	vec2 location = EYEDIR.xz / (elevation + 0.16) * vec2(0.15, 0.12) + vec2(0.31, 0.67);
	float broad = texture(weather_field, location).r;
	float detail = texture(weather_field, location * vec2(1.73, 2.15) + vec2(0.13, 0.69)).g;
	float density = 0.77 * broad + 0.23 * detail;
	float sunlight = texture(weather_field, location - vec2(0.012, 0.019)).r;
	float relief = clamp(0.55 + (sunlight - broad) * 1.45 - density * 0.32, 0.0, 1.0);
	float east = max(dot(EYEDIR.xz, vec2(0.86, -0.51)), 0.0);
	vec3 bank = mix(cloud_shadow, cloud_edge, relief * (0.62 + 0.38 * east));
	sky_color = mix(sky_color, bank, smoothstep(0.27, 0.73, density) * 0.88);
	float break_light = smoothstep(0.02, 0.11, elevation) * (1.0 - smoothstep(0.11, 0.36, elevation));
	sky_color += vec3(0.073, 0.044, 0.016) * east * east * break_light * (0.90 - density);
	if (has_panorama) {
		float longitude = atan(EYEDIR.x, -EYEDIR.z) / 6.2831853 + 0.50 + panorama_heading;
		// In the authored plate the sea horizon sits at 55.7% of its height.
		float latitude = acos(clamp(EYEDIR.y,0.0,1.0)) * (0.557 / 1.5707963);
		float azimuth = fract(longitude);
		float edge_distance = min(azimuth,1.0 - azimuth);
		// The photographed cloud edges have different luminance. Crossfade
		// the two neighboring strips around the back seam of the sphere.
		float sample_u = clamp(azimuth,0.002,0.998);
		vec3 plate = textureLod(panorama,vec2(sample_u,latitude),0.35).rgb;
		if (edge_distance < 0.075) {
			vec3 opposite = textureLod(panorama,vec2(1.0-sample_u,latitude),0.35).rgb;
			float blend = 0.5 * (1.0-smoothstep(0.0,0.075,edge_distance));
			plate = mix(plate,opposite,blend);
		}
		sky_color = mix(sky_color,plate,0.92);
	}
	COLOR = mix(horizon_tint, sky_color, smoothstep(0.001, 0.083, elevation));
}
