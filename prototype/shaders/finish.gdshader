shader_type spatial;
render_mode specular_schlick_ggx;
// Special finishes of the tools and gloves. Patterns live in the object's own
// space, so they need no unwrapped model; see scripts/loadout.gd for the list.
uniform int pattern = 0;
uniform vec3 ground : source_color = vec3(0.1);
uniform vec3 mark : source_color = vec3(0.8);
uniform vec3 glow : source_color = vec3(0.0);
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float gloss : hint_range(0.0, 1.0) = 0.6;
uniform float grain_size = 1.0;
// Bare steel keeps its own colour under a trace of the finish.
uniform float steel : hint_range(0.0, 1.0) = 0.0;
// Gloves: the painted seams and dirt stay, the cloth and guards change colour.
uniform float glove : hint_range(0.0, 1.0) = 0.0;
uniform float pace : hint_range(0.0, 1.0) = 1.0;
// In hand: own field of view, drawn over nearby walls. 0 elsewhere.
uniform float lens = 0.0;
uniform float nearer = 1.0;
varying vec3 rest;
varying vec3 facing;

void vertex() {
	rest = VERTEX;
	facing = NORMAL;
	if (lens > 0.0) {
		float up = PROJECTION_MATRIX[1][1];
		float focal = sign(up) / tan(radians(lens) * 0.5);
		PROJECTION_MATRIX[0][0] *= focal / up;
		PROJECTION_MATRIX[1][1] = focal;
	}
	Z_CLIP_SCALE = nearer;
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	return noise(p) * 0.52 + noise(p * 2.1 + 7.0) * 0.28 + noise(p * 4.3 + 3.0) * 0.20;
}

// Distance to the border between scattered cells, and a value per cell.
vec2 cells(vec3 p) {
	vec3 i = floor(p);
	float first = 9.0;
	float second = 9.0;
	float id = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 c = i + vec3(float(x), float(y), float(z));
		vec3 at = c + vec3(hash(c), hash(c + 19.0), hash(c + 43.0)) * 0.9;
		float d = distance(p, at);
		if (d < first) {
			second = first;
			first = d;
			id = hash(c + 71.0);
		} else {
			second = min(second, d);
		}
	}
	return vec2(second - first, id);
}

void fragment() {
	vec3 p = rest * 34.0 * grain_size;
	vec3 n = normalize(NORMAL);
	float graze = 1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float t = TIME * pace;
	vec3 colour = ground;
	vec3 light = vec3(0.0);
	float rough = 1.0 - gloss;
	float metallic = metal;
	float height = 0.0;
	float coat = 0.0;
	if (pattern == 0) { // Plain cloth or lacquer.
		colour = mix(ground, mark, smoothstep(0.62, 0.72, fbm(p * 0.5)) * 0.35);
	} else if (pattern == 1) { // Tide: rolling swell and torn foam.
		float swell = sin(p.y * 1.5 + 2.2 * fbm(p * 0.45) * 3.0 + t * 0.5);
		float foam = smoothstep(0.72, 0.98, swell + (noise(p * 5.0) - 0.5) * 0.7);
		colour = mix(ground, mark, smoothstep(-1.0, 1.0, swell) * 0.55);
		colour = mix(colour, vec3(0.86, 0.95, 0.93), foam);
		rough = mix(0.16, 0.6, foam);
		coat = 0.7;
	} else if (pattern == 2) { // Embers under a burnt crust.
		vec2 c = cells(p * 0.62 + fbm(p) * 0.6);
		float crack = 1.0 - smoothstep(0.0, 0.13, c.x);
		float breath = 0.55 + 0.45 * sin(t * 1.3 + c.y * 6.0 + p.y * 0.4);
		colour = ground * (0.6 + 0.7 * fbm(p * 2.0));
		light = mix(glow, mark, crack) * crack * crack * (0.35 + breath) * 2.6;
		height = -crack * 0.7;
		rough = 0.92;
	} else if (pattern == 3) { // Mother-of-pearl: thin film, turning with the eye.
		float film = fbm(p * 0.35) * 2.2 + graze * 1.5;
		vec3 rainbow = 0.5 + 0.5 * cos(6.2832 * (film + vec3(0.0, 0.33, 0.67)));
		colour = mix(ground, rainbow, 0.42);
		light = rainbow * pow(graze, 3.0) * 0.22;
		rough = 0.20;
		metallic = 0.35;
		coat = 1.0;
	} else if (pattern == 4) { // Pattern-welded steel.
		float layer = sin((p.y * 0.8 + fbm(p * vec3(0.7, 0.28, 0.7)) * 11.0) * 2.6);
		float line = smoothstep(-0.25, 0.25, layer);
		colour = mix(ground, mark, line);
		rough = mix(0.46, 0.24, line);
		metallic = 0.65;
		height = line * 0.25;
	} else if (pattern == 5) { // Warning stripes, chipped by use.
		float stripe = step(0.5, fract((rest.x + rest.y + rest.z) * 17.0 * grain_size));
		colour = mix(ground, mark, stripe);
		float chip = smoothstep(0.66, 0.70, fbm(p * 1.6));
		colour = mix(colour, vec3(0.38, 0.40, 0.41), chip);
		metallic = chip * 0.8;
		rough = mix(rough, 0.45, chip);
		height = -chip * 0.4;
	} else if (pattern == 6) { // Frost: needles growing from the cells.
		vec2 c = cells(p * 0.9);
		float needle = smoothstep(0.35, 0.0, c.x) * (0.4 + 0.6 * noise(p * vec3(9.0, 2.0, 9.0) + c.y * 20.0));
		colour = mix(ground, mark, clamp(needle + smoothstep(0.45, 0.75, fbm(p * 0.8)) * 0.6, 0.0, 1.0));
		light = glow * pow(graze, 2.5) * 0.30;
		rough = mix(0.10, 0.75, needle);
		height = needle * 0.5;
		coat = 0.5;
	} else if (pattern == 7) { // Black lacquer mended with gold.
		vec2 c = cells(p * 0.33 + fbm(p * 0.9) * 0.35);
		float seam = 1.0 - smoothstep(0.030, 0.055, c.x);
		colour = mix(ground * (0.8 + c.y * 0.5), mark, seam);
		metallic = seam * 0.95;
		rough = mix(0.10, 0.26, seam);
		height = seam * 0.6;
		coat = 1.0 - seam;
	} else if (pattern == 8) { // Carbon twill.
		vec3 a = abs(facing);
		vec2 q = (a.x > a.y && a.x > a.z ? rest.zy : (a.y > a.z ? rest.xz : rest.xy)) * 260.0 * grain_size;
		float over = step(0.5, fract((floor(q.x) + floor(q.y) * 1.0) * 0.25));
		float thread = over > 0.5 ? abs(fract(q.x) - 0.5) : abs(fract(q.y) - 0.5);
		colour = mix(ground, mark, over * 0.55 + 0.25 * (0.5 - thread));
		height = (0.5 - thread) * 0.35;
		rough = mix(0.30, 0.42, over);
		coat = 1.0;
	} else if (pattern == 9) { // Northern lights behind glass.
		float curtain = fbm(vec3(p.x * 0.5, p.y * 0.10 + t * 0.06, p.z * 0.5) + fbm(p * 0.25));
		float veil = smoothstep(0.42, 0.70, curtain) * (0.55 + 0.45 * noise(vec3(p.x * 6.0, p.y * 0.3, p.z * 6.0)));
		float star = step(0.986, hash(floor(p * 7.0)));
		colour = ground;
		light = mix(glow, mark, smoothstep(0.45, 0.72, curtain + rest.y * 0.12)) * (veil * 1.8 + 0.05) + star * 0.7;
		rough = 0.12;
		coat = 1.0;
	} else if (pattern == 10) { // Wreck: paint lifting from rust, salt in the hollows.
		float old = fbm(p * 0.75);
		float rust = smoothstep(0.44, 0.52, old);
		float edge = smoothstep(0.38, 0.45, old) * (1.0 - rust);
		vec3 iron = mix(vec3(0.20, 0.065, 0.025), vec3(0.42, 0.17, 0.05), noise(p * 5.0));
		colour = mix(mix(ground, mark, edge * 0.7), iron, rust);
		colour = mix(colour, vec3(0.75, 0.76, 0.72), smoothstep(0.70, 0.78, fbm(p * 1.9 + 11.0)) * 0.7);
		height = (1.0 - rust) * 0.5 - noise(p * 6.0) * 0.3 * rust;
		rough = mix(0.55, 0.96, rust);
	} else if (pattern == 11) { // The island, drawn in contour lines.
		float land = fbm(p * 0.30) * 13.0;
		float wide = fwidth(land) + 0.02;
		float line = 1.0 - smoothstep(0.05, 0.05 + wide, abs(fract(land) - 0.5));
		float bold = 1.0 - smoothstep(0.02, 0.02 + wide * 0.4, abs(fract(land * 0.2) - 0.5));
		colour = mix(ground, mark, clamp(line * 0.75 + bold, 0.0, 1.0));
	} else { // The deep: living lights in black water.
		vec2 c = cells(p * 0.8);
		float seed = step(0.62, c.y);
		float point = smoothstep(0.35, 0.62, c.x) * seed;
		float pulse = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(t * 1.1 + c.y * 40.0), 2.0);
		colour = mix(ground, mark, smoothstep(0.4, 0.7, fbm(p * 0.6)) * 0.4);
		light = glow * (point * pulse * 3.0 + 0.05 + pow(graze, 3.0) * 0.30);
		rough = 0.22;
		coat = 0.8;
	}
	if (steel > 0.0) {
		float brush = noise(rest * vec3(900.0, 60.0, 900.0));
		colour = mix(vec3(0.42, 0.45, 0.47) * (0.85 + 0.3 * brush), colour, 0.38);
		light *= 0.6;
		metallic = 0.62;
		rough = 0.26 + 0.16 * brush;
		coat = 0.0;
	}
	if (glove > 0.0) {
		vec3 worn = COLOR.rgb;
		float value = max(worn.r, max(worn.g, worn.b));
		float bright = value - min(worn.r, min(worn.g, worn.b));
		float guard = smoothstep(0.18, 0.42, bright);
		float band = smoothstep(0.62, 0.80, min(worn.r, min(worn.g, worn.b)));
		// Dirt and seams of the original paint, kept as shading.
		float used = mix(clamp(value / 0.30, 0.25, 1.15), clamp(value / 0.75, 0.45, 1.1), guard);
		colour = mix(mix(colour, mix(colour, mark, 0.75), guard) * used, worn, band);
		light *= mix(1.0, 0.0, band) * 0.8;
		rough = mix(max(rough, 0.45), 0.6, band);
		coat *= 0.4;
		// Woven cloth.
		height += 0.10 * sin(rest.x * 2600.0) * sin(rest.y * 2600.0 + rest.z * 2600.0);
	}
	vec3 a = dFdx(VERTEX);
	vec3 b = dFdy(VERTEX);
	vec3 r = cross(b, n);
	vec3 s = cross(n, a);
	float det = dot(a, r);
	vec3 slope = sign(det) * (dFdx(height) * r + dFdy(height) * s) * 0.0007;
	NORMAL = normalize(abs(det) * n - slope);
	ALBEDO = colour;
	EMISSION = light;
	ROUGHNESS = clamp(rough, 0.06, 1.0);
	METALLIC = metallic;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.08;
	// Edges answer the light round them.
	RIM = 0.25;
	RIM_TINT = 0.4;
}
