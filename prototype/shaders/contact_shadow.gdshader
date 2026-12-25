shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_back, shadows_disabled;

// Soft darkening where a fitting meets the floor. The quad overlaps the fitting
// by MARGIN on every side; its height scale carries the strength.
const float MARGIN = 0.45;
varying vec2 at;
varying flat vec2 half_size;
varying flat float strength;

void vertex() {
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	half_size = size * 0.5 - MARGIN;
	at = VERTEX.xz * size;
	strength = length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	vec2 gap = max(abs(at) - half_size, vec2(0.0));
	float reach = clamp(1.0 - length(gap) / MARGIN, 0.0, 1.0);
	ALBEDO = vec3(0.0);
	ALPHA = strength * reach * reach * (1.0 - smoothstep(22.0, 32.0, length(VERTEX)));
	FOG = vec4(0.0);
}
