shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// The tower rotates as one piece during the earthquake. Room rows, curtains
// and slab joints are anchored to the facade, including when the camera moves.
uniform float row_offset = 0.0;
uniform float storey_pitch = 4.0;
uniform bool aube_glass = false;
uniform bool storm_damage = false;
uniform float height_above_tide = 0.0;
uniform float surge_limit = 96.0;
varying vec3 tower_position;
varying vec3 tower_normal;
varying flat vec3 viewer;

float room_code(vec2 cell) {
	vec3 h = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void vertex() {
	tower_position = VERTEX + vec3(0.0, row_offset, 0.0);
	tower_normal = NORMAL;
	viewer = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz + vec3(0.0, row_offset, 0.0);
}

void fragment() {
	float side = abs(tower_normal.x) > 0.5 ? tower_position.z : tower_position.x;
	vec2 metric = vec2((side + 12.0) / 4.0, tower_position.y / storey_pitch);
	vec2 cell = floor(metric);
	vec2 pane = fract(metric);
	float group = room_code(cell + vec2(73.0 * tower_normal.x, 29.0 * tower_normal.z));
	vec2 span = fwidth(metric);
	// Average the room grid before it becomes smaller than a pixel.
	float lod = smoothstep(0.16, 0.60, max(span.x, span.y));
	vec2 soft = max(span, vec2(0.002));
	vec2 frame = smoothstep(vec2(0.014) - soft, vec2(0.014) + soft, vec2(min(pane.x, 1.0 - pane.x), abs(pane.x - 0.62) + 0.006));
	float open_glass = min(frame.x, frame.y) * smoothstep(0.10 - soft.y, 0.10 + soft.y, pane.y) * (1.0 - smoothstep(0.93 - soft.y, 0.93 + soft.y, pane.y));

	// Behind each pane, a room in true depth: the view ray meets a wall, the
	// floor or the ceiling, so interiors slide as the camera moves.
	bool gable = abs(tower_normal.x) > 0.5;
	vec3 look = normalize(tower_position - viewer);
	vec3 ray = vec3(gable ? look.z : look.x, look.y, max(-dot(look, tower_normal), 0.02));
	ray += vec3(lessThan(abs(ray), vec3(0.0001))) * 0.0001;
	vec3 room = vec3(4.0, storey_pitch, 3.6 + 2.6 * group);
	vec3 entry = vec3(pane * room.xy, 0.0);
	vec3 exits = (step(vec3(0.0), ray) * room - entry) / ray;
	float travel = min(min(exits.x, exits.y), exits.z);
	vec3 hit = entry + ray * travel;
	float tint = room_code(cell + vec2(11.0, 47.0));
	vec3 paint = mix(vec3(0.38, 0.33, 0.27), vec3(0.24, 0.31, 0.32), step(0.55, tint));
	vec3 inside = paint * 0.62;
	if (travel == exits.y) {
		inside = ray.y < 0.0 ? mix(vec3(0.16, 0.10, 0.06), vec3(0.09, 0.15, 0.16), step(0.5, tint)) : vec3(0.46, 0.45, 0.42);
	} else if (travel == exits.z) {
		// A door, or a bed head with its two lamps, against the far wall.
		vec2 far = hit.xy - vec2(1.0 + 2.0 * tint, 0.0);
		inside = paint;
		inside = mix(inside, vec3(0.13, 0.08, 0.05), step(abs(far.x), 0.46) * step(far.y, 2.15) * step(tint, 0.6));
		inside = mix(inside, vec3(0.30, 0.13, 0.09) * (0.7 + 0.6 * group), step(abs(far.x), 0.95) * step(far.y, 1.15) * step(0.6, tint));
	}
	float daylight = exp(-hit.z * 0.36);
	float lit = smoothstep(0.80, 0.84, room_code(cell + vec2(73.0 * tower_normal.x + 5.0, 29.0 * tower_normal.z)));
	float lamp = 1.0 / (1.0 + 0.55 * dot(hit - vec3(2.0, room.y - 0.3, room.z * 0.5), hit - vec3(2.0, room.y - 0.3, room.z * 0.5)));

	// Drawn curtains hang just behind the glass and hide part of the room.
	vec2 behind = pane + ray.xy / ray.z * 0.16 / room.xy;
	float drawn = 0.06 + 0.44 * pow(group, 2.2);
	float curtain = 1.0 - smoothstep(drawn - 0.01, drawn + 0.01, min(behind.x, 1.0 - behind.x));
	float folds = 0.74 + 0.26 * sin(behind.x * 92.0 + tint * 6.0);
	vec3 cloth = mix(vec3(0.42, 0.37, 0.29), vec3(0.20, 0.27, 0.28), step(0.66, tint)) * folds;
	inside = mix(inside * daylight, cloth * 0.72, curtain);
	float glow = lit * mix(lamp * 2.6, 0.34, curtain) * open_glass;

	vec3 average = vec3(0.088, 0.088, 0.080);
	inside = mix(inside, average, lod);
	glow = mix(glow, 0.055, lod);
	open_glass = mix(open_glass, 0.78, lod);
	if (aube_glass) { inside *= vec3(1.06, 0.98, 0.92); }
	vec3 trim = vec3(0.075, 0.106, 0.115);
	// The slab edge above shades the head of the glass.
	float head = mix(smoothstep(0.93, 0.70, pane.y), 0.72, lod);
	ALBEDO = mix(trim, inside * (0.45 + 0.55 * head), open_glass);
	vec3 warm = mix(vec3(0.42, 0.25, 0.11), vec3(0.34, 0.29, 0.21), tint) * mix(vec3(1.0), inside * 3.2 + 0.25, 1.0 - lod);
	if (abs(tower_normal.y) > 0.8) { ALBEDO = vec3(0.15, 0.17, 0.17); glow = 0.0; open_glass = 0.0; }
	METALLIC = mix(0.36, 0.0, open_glass);
	SPECULAR = mix(0.5, 1.0, open_glass);
	ROUGHNESS = mix(0.58, mix(0.07, 0.20, lod), open_glass);
	// Panes are never set perfectly true: each one catches its own piece of sky.
	if (abs(tower_normal.y) < 0.8) {
		vec2 tilt = (vec2(group, tint) - 0.5) * 0.030 * open_glass * (1.0 - lod);
		vec3 bent = tower_normal + vec3(gable ? 0.0 : tilt.x, tilt.y, gable ? tilt.x : 0.0);
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz);
	}
	if (storm_damage && abs(tower_normal.y) < 0.8) {
		// Dark interiors behind washed-out panes, with a ragged mineral line
		// measured above the ordinary tide on the stationary lower shaft.
		float height = tower_position.y + height_above_tide;
		float splash = surge_limit * (0.78 + 0.035 * sin(side * 0.13 + 1.0) + 0.022 * sin(side * 0.41) + 0.07 * room_code(vec2(cell.x, 3.0)));
		float inundated = 1.0 - smoothstep(splash - 17.0, splash, height);
		float damage = room_code(cell + vec2(3.0, 7.0));
		float broken = step(0.94 - inundated * 0.56, damage) * open_glass;
		float tooth = step(0.19 * room_code(vec2(floor(pane.x * 17.0), cell.y)), min(pane.y - 0.18, 0.93 - pane.y));
		ALBEDO *= 1.0 - 0.77 * inundated;
		ALBEDO = mix(ALBEDO, vec3(0.011, 0.016, 0.019), broken * tooth);
		ALBEDO += vec3(0.11, 0.092, 0.068) * (1.0 - smoothstep(0.1, 2.0, abs(height - splash + 4.0)));
		ROUGHNESS = mix(ROUGHNESS, 0.92, max(inundated, broken));
		METALLIC *= 1.0 - broken;
		SPECULAR *= 1.0 - 0.85 * max(broken, inundated);
		glow *= (1.0 - inundated) * (1.0 - broken) * step(0.53, damage);
	}
	EMISSION = glow * warm;
}
