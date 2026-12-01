shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;

uniform vec4 deep_color : source_color = vec4(0.047, 0.146, 0.18, 1.0);
uniform vec4 crest_color : source_color = vec4(0.25, 0.39, 0.405, 1.0);
uniform vec4 foam_color : source_color = vec4(0.67, 0.76, 0.73, 1.0);
uniform sampler2D weather_field : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float front = 0.0;
uniform vec2 half_extent = vec2(3200.0);
varying vec2 sea_xz;
varying float crest;

// Redistribute the existing water grid toward the island while retaining
// its exact far edges and triangle count.
void vertex() {
	vec2 ratio = clamp(VERTEX.xz / half_extent, vec2(-1.0), vec2(1.0));
	VERTEX.xz *= vec2(0.07) + 0.93 * ratio * ratio;
	sea_xz = VERTEX.xz;
	float amplitude = mix(0.55, 1.43, front);
	vec2 primary = vec2(0.044, 0.023);
	vec2 cross_sea = vec2(-0.021, 0.063);
	vec2 long_swell = vec2(0.018, -0.012);
	float a = dot(sea_xz, primary) + clock * 0.53;
	float b = dot(sea_xz, cross_sea) - clock * 0.34;
	float c = dot(sea_xz, long_swell) + clock * 0.23;
	VERTEX.y += amplitude * (0.74 * sin(a) + 0.37 * sin(b) + 0.22 * sin(c));
	vec2 gradient = amplitude * (0.74 * cos(a) * primary + 0.37 * cos(b) * cross_sea + 0.22 * cos(c) * long_swell);
	NORMAL = normalize(vec3(-gradient.x, 1.0, -gradient.y));
	crest = sin(a) * 0.66 + sin(b) * 0.34;
}

void fragment() {
	// All drifting offsets form closed orbits at the bounded ocean clock.
	vec2 drift = vec2(sin(clock * 0.01), cos(clock * 0.01)) * 0.21;
	vec2 texture_uv = sea_xz * vec2(0.009, 0.014);
	vec3 field = texture(weather_field, texture_uv + drift).rgb;
	float rib = sin(dot(sea_xz, vec2(0.25, 0.14)) + clock * 1.10 + field.r * 4.0);
	float chop = sin(dot(sea_xz, vec2(-0.11, 0.31)) - clock * 0.85 + field.g * 3.0);
	float whitecap = smoothstep(0.32, 0.80, crest) * smoothstep(0.42, 0.75, field.g + rib * 0.09);
	float windrows = smoothstep(0.80, 0.98, rib) * smoothstep(0.48, 0.84, field.g) * (0.08 + 0.27 * front);
	float foam = clamp(whitecap * mix(0.10, 0.84, front) + windrows, 0.0, 0.90);
	vec3 surface = mix(deep_color.rgb, crest_color.rgb, 0.12 + 0.25 * field.r + max(crest, 0.0) * 0.15);
	ALBEDO = mix(surface, foam_color.rgb, foam);
	NORMAL_MAP = normalize(vec3(rib * 0.18 + (field.b - 0.5) * 0.16, chop * 0.15, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.60 + front * 0.27;
	ROUGHNESS = 0.26 + 0.28 * foam + 0.06 * field.r;
	METALLIC = 0.14;
	SPECULAR = 0.58;
}
