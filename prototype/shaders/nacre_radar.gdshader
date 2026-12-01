shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float clock = 0.0;
uniform float alert : hint_range(0.0, 1.0) = 0.0;

float edge(float value, float width) {
	return 1.0 - smoothstep(width, width + 0.004, abs(value));
}

void fragment() {
	vec2 p = vec2(UV.x * 1.87, 1.0 - UV.y);
	vec2 grid = abs(fract(p * 12.0 + 0.5) - 0.5);
	float gridline = 1.0 - smoothstep(0.004, 0.029, min(grid.x, grid.y));
	vec3 color = mix(vec3(0.006, 0.026, 0.033), vec3(0.033, 0.12, 0.132), gridline * 0.72);

	// Stylised coastal chart of Nacre. A narrow contour separates the island from the sea.
	vec2 shore = (p - vec2(1.23, 0.51)) / vec2(0.35, 0.22);
	float coast_angle = atan(shore.y, shore.x);
	float coast = length(shore) - 1.0 - 0.14 * sin(3.0 * coast_angle + 1.0) - 0.10 * cos(5.0 * coast_angle);
	color = mix(color, vec3(0.046, 0.18, 0.15), 1.0 - smoothstep(-0.012, 0.012, coast));
	color = mix(color, vec3(0.23, 0.47, 0.36), edge(coast, 0.021));
	float port = length(p - vec2(1.17, 0.42));
	color = mix(color, vec3(0.68, 0.91, 0.77), edge(port - 0.016, 0.003));

	// Two asymmetric precipitation bands spiral out from the eye; brighter echoes mark heavier rain.
	vec2 d = p - vec2(0.74, 0.52);
	float r = length(d);
	float angle = atan(d.y, d.x);
	float rotation = angle - 8.3 * r + clock * 0.26;
	float amplitude = 0.5 + 0.5 * sin(3.0 * rotation + 0.48 * sin(angle + 3.2 * r));
	float extent = 0.33 + 0.069 * sin(2.0 * angle + 1.0) + 0.018 * cos(5.0 * angle);
	float echo = smoothstep(0.022, 0.090, r) * (1.0 - smoothstep(0.12, extent, r));
	echo *= 0.42 + 0.70 * amplitude;
	vec3 weather = mix(vec3(0.05, 0.35, 0.35), vec3(0.03, 0.56, 0.34), smoothstep(0.12, 0.34, echo));
	weather = mix(weather, vec3(0.92, 0.80, 0.18), smoothstep(0.36, 0.58, echo));
	weather = mix(weather, vec3(0.96, 0.30, 0.07), smoothstep(0.64, 0.88, echo));
	color = mix(color, weather, smoothstep(0.045, 0.14, echo));
	float eye = length(d + vec2(0.004, 0.0));
	color = mix(color, vec3(0.10, 0.63, 0.55), edge(eye - 0.028, 0.004) * 0.8);

	// The offshore tsunami buoy is distinct from the atmospheric return.
	float dist = length(p - vec2(1.22, 0.26));
	float radius = 0.045 + 0.19 * fract(clock * 0.77);
	color = mix(color, vec3(0.98, 0.36, 0.095), alert * edge(dist - radius, 0.003));
	color = mix(color, vec3(1.0, 0.65, 0.19), alert * (1.0 - smoothstep(0.009, 0.015, dist)));
	ALBEDO = color;
}
