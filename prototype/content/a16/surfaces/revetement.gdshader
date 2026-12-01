shader_type spatial;

// Same metre-based UV scale on independently batched boxes and on changing-room returns.
// Compute the face projection once per vertex. The material needs one texture sample.
uniform sampler2D surface_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 metres_per_repeat = vec2(1.0);
uniform float surface_roughness : hint_range(0.0, 1.0) = 0.76;
varying vec2 surface_uv;

void vertex() {
	vec3 position_m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 normal_m = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL));
	vec2 projected = position_m.xz;
	if (normal_m.x > 0.7) {
		projected = position_m.zy;
	} else if (normal_m.z > 0.7) {
		projected = position_m.xy;
	}
	surface_uv = projected / metres_per_repeat;
}

void fragment() {
	ALBEDO = texture(surface_map, surface_uv).rgb;
	ROUGHNESS = surface_roughness;
}
