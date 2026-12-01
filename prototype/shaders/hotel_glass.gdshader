shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// The tower rotates as one piece during the earthquake. Room rows, curtains
// and slab joints are anchored to the facade, including when the camera moves.
uniform float row_offset = 0.0;
uniform float storey_pitch = 4.0;
uniform bool aube_glass = false;
varying vec3 tower_position;
varying vec3 tower_normal;

float room_code(vec2 cell) {
	vec3 h = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void vertex() {
	tower_position = VERTEX + vec3(0.0, row_offset, 0.0);
	tower_normal = NORMAL;
}

void fragment() {
	float side = abs(tower_normal.x) > 0.5 ? tower_position.z : tower_position.x;
	vec2 metric = vec2((side + 12.0) / 4.0, tower_position.y / storey_pitch);
	vec2 cell = floor(metric);
	vec2 pane = fract(metric);
	float group = room_code(cell + vec2(73.0 * tower_normal.x, 29.0 * tower_normal.z));
	float open_glass = smoothstep(0.028, 0.046, min(pane.x, 1.0-pane.x))
			* smoothstep(0.20, 0.24, pane.y) * (1.0 - smoothstep(0.88, 0.91, pane.y));
	float cut = 0.12 + group * 0.58;
	float curtain = 1.0 - smoothstep(cut - 0.02, cut + 0.02, pane.x);
	float glow = smoothstep(0.79, 0.89, group) * curtain * open_glass;
	vec3 glazing = mix(vec3(0.042, 0.108, 0.131), vec3(0.118, 0.246, 0.269), group);
	if (aube_glass) { glazing = glazing * vec3(1.12, 0.95, 0.87); }
	float stripe = smoothstep(0.62, 0.97, pane.y + pane.x * 0.11);
	glazing += vec3(0.017, 0.029, 0.030) * stripe;
	vec3 trim = vec3(0.075, 0.106, 0.115);
	ALBEDO = mix(mix(trim, glazing, open_glass), vec3(0.38, 0.285, 0.192), glow);
	if (abs(tower_normal.y) > 0.8) { ALBEDO = vec3(0.15, 0.17, 0.17); glow = 0.0; }
	METALLIC = mix(0.36, 0.57, open_glass);
	ROUGHNESS = mix(0.58, 0.22, open_glass);
	EMISSION = glow * vec3(0.26, 0.138, 0.055);
}
