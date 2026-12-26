shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Dust hanging in the cone of a ceiling lamp, for every renderer. Densest under
// the lamp and through the middle of the cone; gone when the eye is inside it.
uniform sampler2D dust : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.66);
uniform float strength = 0.20;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float through = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	float fall = pow(max(1.0 - UV.y * 2.0, 0.0), 1.7) * smoothstep(0.0, 0.03, UV.y);
	float drift = texture(dust, vec2(at.x + at.z, at.y) * 0.21 + vec2(TIME * 0.006, -TIME * 0.004)).a;
	float near = smoothstep(0.8, 3.0, -VERTEX.z);
	ALBEDO = tint * through * fall * mix(0.8, 1.15, drift) * near * strength;
}
