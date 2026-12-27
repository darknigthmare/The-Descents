shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// One puff of torn water facing the eye: droplets over a thin mist.
uniform sampler2D lace : repeat_enable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(0.8, 0.86, 0.87);
uniform float cover = 0.42;
varying float seed;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	seed = INSTANCE_CUSTOM.x;
	float c = cos(seed), s = sin(seed);
	vec2 corner = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy * size;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(corner, 0.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float reach = length(p);
	float torn = texture(lace, UV * 0.31 + seed * vec2(0.37, 0.61)).a;
	float drops = texture(lace, UV * 1.3 + seed * vec2(0.71, 0.13)).a;
	// The lace eats the puff from its rim inwards, and faster as it falls apart.
	float left = torn * 0.95 + drops * 0.45 - reach * 0.75 - (1.0 - COLOR.a) * 0.35;
	float body = smoothstep(0.02, 0.50, left) * (1.0 - smoothstep(0.70, 1.0, reach));
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, texture(scene_depth, SCREEN_UV).r) * 2.0 - 1.0;
	#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, texture(scene_depth, SCREEN_UV).r);
	#endif
	vec4 behind = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float solid = -behind.z / max(behind.w, 0.0000001);
	float soft = clamp((solid + VERTEX.z) / 2.5, 0.0, 1.0);
	ALBEDO = tint * mix(0.82, 1.12, torn);
	ALPHA = body * COLOR.a * cover * soft * smoothstep(1.0, 6.0, -VERTEX.z);
}
