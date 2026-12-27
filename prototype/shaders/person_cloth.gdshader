shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// A photographed garment. Vertex red marks what takes the colour the game asks
// for: the picture keeps folds, seams and wear, the uniform gives the dye.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 dye : source_color = vec3(0.5);
uniform float light = 0.3;
uniform float dyed = 1.0;
uniform float roughness = 0.88;
#include "res://shaders/crust.gdshaderinc"

void fragment() {
	vec3 seen = texture(picture, UV).rgb;
	float fold = dot(seen, vec3(0.2126, 0.7152, 0.0722)) / light;
	ALBEDO = mix(seen, dye * mix(1.0, min(fold, 1.9), 0.82), COLOR.r * dyed);
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = roughness;
	SPECULAR = 0.28;
	// Fibres standing at the edge of the cloth.
	RIM = 0.18;
	RIM_TINT = 0.8;
	if (share > 0.0) {
		// Nobody has washed these for a long time: the colour is gone, the dirt stays.
		vec2 deposit = crust_at(UV);
		ALBEDO = mix(vec3(dot(ALBEDO, vec3(0.3, 0.6, 0.1))), ALBEDO, 0.3) * 0.75;
		ALBEDO = mix(ALBEDO, crust, deposit.x * 0.75) * (1.0 - 0.35 * ember * deposit.x * deposit.y);
		EMISSION = vec3(1.0, 0.22, 0.03) * ember * deposit.x * deposit.y * deposit.y * 0.5;
	}
	if (!FRONT_FACING) {
		ALBEDO *= 0.45;
	}
}
