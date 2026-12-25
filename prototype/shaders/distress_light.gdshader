shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// A small hot core with a soft halo that always faces the lens.
uniform vec3 tint : source_color = vec3(1.0, 0.8, 0.5);
uniform float strength : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float halo = pow(max(1.0 - d, 0.0), 3.2);
	float core = 1.0 - smoothstep(0.06, 0.15, d);
	ALBEDO = (tint * halo * 0.9 + mix(tint, vec3(1.0), 0.6) * core * 1.6) * strength;
}
