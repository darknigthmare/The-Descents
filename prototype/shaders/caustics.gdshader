shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Light thrown back by a basin onto the ceiling or wall that faces it.
uniform sampler2D swell : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.45, 0.85, 0.90);
uniform float strength = 0.11;
uniform float pace : hint_range(0.0, 1.0) = 1.0;
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float t = TIME * 0.008 * pace;
	float a = texture(swell, at / 5.3 + t * vec2(1.0, 0.6)).a;
	float b = texture(swell, at.yx / 6.1 - t * vec2(0.7, 1.0)).a;
	vec2 q = UV * 2.0 - 1.0;
	float fade = 1.0 - smoothstep(0.25, 1.0, length(q));
	ALBEDO = tint * pow(min(a, b), 3.0) * 4.5 * fade * strength;
}
