shader_type spatial;
render_mode cull_back;
#include "res://shaders/nacre_cloud_shadow.gdshaderinc"

uniform float sea_level_y;
uniform float tide_offset = 0.0;
varying vec3 surface_pos;
varying float height_above_water;

void vertex() {
	surface_pos = VERTEX;
	height_above_water = VERTEX.y - sea_level_y - tide_offset;
}

void fragment() {
	vec3 p = surface_pos;
	float seam = sin(p.y * 0.57 + p.x * 0.095 + 0.8 * sin(p.z * 0.095));
	float grain = sin(p.x * 0.61 + sin(p.z * 0.48)) * sin(p.z * 0.55 + p.y * 0.21);
	float stratum = smoothstep(0.26, 0.82, seam) * 0.09 + grain * 0.045;
	float wet_edge = 1.0 - smoothstep(0.8, 5.0, height_above_water);
	ALBEDO = COLOR.rgb * (0.97 + stratum - wet_edge * 0.14);
	ALBEDO *= (1.0 - 0.26 * wetness) * cloud_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	ROUGHNESS = mix(0.87, 0.49, max(wet_edge, wetness * 0.8));
	SPECULAR = 0.34;
}
