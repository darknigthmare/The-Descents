shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The skin of a threat: a person's, tinted, under a cracked deposit. Its own light and dark spots give pores and creases; light
// bleeds red past the terminator in both renderers (skin_light.gdshaderinc).
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tone : source_color = vec3(1.0);
#include "res://shaders/skin_light.gdshaderinc"
#include "res://shaders/crust.gdshaderinc"

float light_at(vec2 at) {
	return dot(texture(picture, at).rgb, vec3(0.3, 0.6, 0.1));
}

void fragment() {
	vec4 seen = texture(picture, UV);
	float step_size = 1.0 / 2048.0;
	float close = 1.0 - smoothstep(1.4, 4.0, -VERTEX.z);
	if (close > 0.0) {
		float here = light_at(UV);
		vec2 slope = vec2(light_at(UV + vec2(step_size, 0.0)) - here, light_at(UV + vec2(0.0, step_size)) - here) / max(here, 0.05);
		NORMAL_MAP = vec3(clamp(vec2(0.5) + vec2(-slope.x, slope.y) * 1.3, 0.0, 1.0), 1.0);
		NORMAL_MAP_DEPTH = close;
	}
	// The picture was lit when it was taken: fair skin gives back three quarters of it.
	ALBEDO = seen.rgb * tone * 0.8;
	vec2 deposit = crust_at(UV);
	ALBEDO = mix(ALBEDO, crust * (0.75 + 0.5 * light_at(UV)), deposit.x * 0.85);
	ALBEDO *= 1.0 - mix(0.38, 0.75, ember) * deposit.x * deposit.y;
	EMISSION = vec3(1.0, 0.22, 0.03) * ember * deposit.x * deposit.y * deposit.y * 1.6;
	ROUGHNESS = mix(0.42, 0.92, deposit.x);
	SPECULAR = 0.36;
	SSS_STRENGTH = 0.12 * (1.0 - deposit.x);
	flesh = 1.0 - deposit.x;
	if (UV.x > 0.764 && UV.y > 0.863) {
		ALBEDO *= 0.06;
		EMISSION = vec3(0.0);
		SPECULAR = 0.0;
	}
}
