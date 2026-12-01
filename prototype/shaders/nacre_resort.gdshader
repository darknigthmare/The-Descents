shader_type spatial;
render_mode cull_back;

uniform float sea_level_y;
uniform float tide_offset = 0.0;
varying vec3 local_m;
varying vec3 face;
varying float flood_height;

void vertex() {
	vec3 span = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local_m = (VERTEX + 0.5) * span;
	face = NORMAL;
	flood_height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - sea_level_y - tide_offset;
}

void fragment() {
	float u = mix(local_m.x, local_m.z, step(0.7, abs(face.x)));
	float bay = fract(u / 3.05);
	float storey = fract(local_m.y / 3.10);
	float glass = smoothstep(0.10,0.16,bay) * (1.0-smoothstep(0.82,0.90,bay));
	glass *= smoothstep(0.18,0.25,storey) * (1.0-smoothstep(0.77,0.85,storey));
	glass *= 1.0 - step(0.6, abs(face.y));
	float seed = fract(sin(dot(floor(vec2(u / 3.05, local_m.y / 3.1)),vec2(14.1,57.7))) * 4521.0);
	vec3 glazing = mix(vec3(0.032,0.080,0.096), vec3(0.15,0.25,0.26), seed);
	float tide = 1.0 - smoothstep(0.7, 3.5, flood_height);
	ALBEDO = mix(COLOR.rgb * (1.0 - 0.28 * tide), glazing, glass);
	ROUGHNESS = mix(0.78 - 0.17 * tide, 0.26, glass);
	METALLIC = 0.12 * glass;
}
