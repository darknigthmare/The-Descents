#include "res://shaders/nacre_clouds.gdshaderinc"
// Set by maritime_atmosphere.gd on every outdoor surface that follows the weather.
uniform sampler2D weather_field : filter_linear_mipmap, repeat_enable;
uniform vec2 cloud_drift = vec2(0.0);
uniform float cloud_front = 0.0;
uniform bool cloud_fair = false;
uniform float cloud_shadow = 0.0;
uniform vec3 cloud_sun = vec3(0.0, 1.0, 0.0);
uniform float wetness = 0.0;

float cloud_light(vec3 world) {
	vec2 at = world.xz + cloud_sun.xz / max(cloud_sun.y, 0.12) * (CLOUD_BASE + 120.0 - world.y);
	return 1.0 - cloud_shadow * cloud_cover(weather_field, at, cloud_drift, cloud_front, cloud_fair);
}
