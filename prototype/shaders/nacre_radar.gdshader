shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Weather radar of the watch room: rain cells, range rings, the island and buoy 04.
uniform float clock = 0.0;
uniform float alert : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.52 + noise(p * 2.1 + 7.3) * 0.28 + noise(p * 4.3 + 1.9) * 0.14 + noise(p * 9.1) * 0.06;
}

float line(float value, float width) {
	float soft = fwidth(value) + 0.0004;
	return 1.0 - smoothstep(width, width + soft, abs(value));
}

void fragment() {
	vec2 p = vec2(UV.x * 1.87, 1.0 - UV.y);
	vec2 home = vec2(1.24, 0.50);
	vec2 q = p - home;
	float far = length(q);
	float bearing = atan(q.y, q.x);
	vec3 ink = vec3(0.10, 0.46, 0.48);
	vec3 color = vec3(0.004, 0.020, 0.028) + vec3(0.0, 0.012, 0.016) * (1.0 - far);

	// Two rain bands wind into the eye. Echoes are blocky at the edge, as on a real sweep.
	vec2 cell = floor(p * 190.0) / 190.0;
	vec2 d = cell - vec2(0.60, 0.53);
	float r = length(d);
	float turn = atan(d.y, d.x) + 5.2 * log(r + 0.045) + clock * 0.24;
	float arms = pow(0.5 + 0.5 * cos(turn * 2.0), 1.6);
	vec2 spun = mat2(vec2(cos(clock * 0.1), sin(clock * 0.1)), vec2(-sin(clock * 0.1), cos(clock * 0.1))) * d;
	float rain = (arms * 0.78 + 0.34) * smoothstep(0.020, 0.060, r) * (1.0 - smoothstep(0.16, 0.56, r));
	rain *= 0.42 + 1.05 * fbm(spun * 15.0 + 3.0);
	rain += 0.40 * exp(-pow((r - 0.062) / 0.022, 2.0));
	vec3 echo = mix(vec3(0.02, 0.17, 0.24), vec3(0.03, 0.40, 0.36), smoothstep(0.16, 0.32, rain));
	echo = mix(echo, vec3(0.24, 0.62, 0.24), smoothstep(0.32, 0.46, rain));
	echo = mix(echo, vec3(0.88, 0.70, 0.16), smoothstep(0.46, 0.60, rain));
	echo = mix(echo, vec3(0.86, 0.24, 0.08), smoothstep(0.62, 0.80, rain));
	color = mix(color, echo * 0.86, smoothstep(0.10, 0.17, rain) * 0.94);

	// Chart: range rings, bearings and Nacre's outline.
	for (int i = 1; i <= 5; i++) {
		color += ink * line(far - float(i) * 0.19, 0.0006) * 0.42;
	}
	color += ink * (line(q.x, 0.0005) + line(q.y, 0.0005)) * 0.26;
	color += ink * line(fract(bearing / TAU * 72.0) - 0.5, 0.02) * step(0.93, far) * step(far, 0.95) * 0.9;
	vec2 shore = q / vec2(0.150, 0.092);
	float round_ = atan(shore.y, shore.x);
	float coast = length(shore) - 1.0 - 0.15 * sin(3.0 * round_ + 1.0) - 0.11 * cos(5.0 * round_) - 0.05 * sin(11.0 * round_);
	color = mix(color, vec3(0.050, 0.125, 0.115), 1.0 - smoothstep(-0.02, 0.02, coast));
	color = mix(color, vec3(0.62, 0.86, 0.76), line(coast, 0.012));
	for (int i = 0; i < 2; i++) {
		vec2 tower = abs(q - vec2(-0.022 + float(i) * 0.040, 0.010));
		color = mix(color, vec3(0.95, 0.93, 0.80), 1.0 - step(0.011, max(tower.x, tower.y)));
	}

	// The beam and its afterglow.
	float beam = fract((bearing + clock * 2.4) / TAU);
	color += vec3(0.05, 0.30, 0.28) * pow(beam, 14.0) * step(far, 0.95) * 0.75;

	// Buoy 04 and the fronts it reports, closing on the island.
	vec2 buoy = p - vec2(1.33, 0.16);
	float wave = fract(clock * 0.62);
	float front = length(buoy + vec2(0.0, 0.06));
	float facing = smoothstep(0.1, 0.9, normalize(buoy + vec2(0.0, 0.06)).y);
	for (int i = 0; i < 3; i++) {
		float reach = 0.07 + 0.10 * (float(i) + wave);
		color = mix(color, vec3(1.0, 0.36, 0.12), alert * facing * line(front - reach, 0.0022) * (1.0 - reach * 2.2));
	}
	vec2 mark = abs(buoy);
	color = mix(color, mix(vec3(0.6, 0.8, 0.7), vec3(1.0, 0.52, 0.16), alert), 1.0 - step(0.011, mark.x + mark.y));
	color = mix(color, vec3(1.0, 0.45, 0.14), alert * line(max(mark.x, mark.y) - 0.028, 0.0016) * step(0.3, fract(clock * 1.9)));

	// Panel: scan structure and a slight fall-off at the edge.
	vec2 border = min(UV, 1.0 - UV);
	color *= 0.90 + 0.10 * sin(UV.y * 1500.0) * (1.0 - smoothstep(0.0, 0.004, fwidth(UV.y)));
	color *= smoothstep(0.0, 0.03, min(border.x * 1.87, border.y));
	color *= 1.15;
	// Colours are picked as seen on screen; the desktop renderer works in linear light.
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(color, vec3(0.0)), vec3(2.2));
}
