shader_type spatial;
// Torn concrete. Cast faces keep pores, hairline cracks and sometimes their
// tiles; broken sides show the gravel. Dust settles on top, damp underneath.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.6);
varying vec3 place;
varying vec3 facing;
varying vec3 body;
varying vec3 span;
varying flat vec3 cut;
varying flat float piece;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Distance to the two nearest pebbles, and the shade of the nearest.
vec3 gravel(vec3 p) {
	vec3 i = floor(p - 0.5);
	vec3 near = vec3(9.0, 9.0, 0.0);
	for (int k = 0; k < 8; k++) {
		vec3 c = i + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2));
		float h = hash(c);
		vec3 seat = c + 0.5 + (vec3(h, fract(h * 17.3), fract(h * 91.7)) - 0.5) * 0.7;
		float d = length(p - seat);
		if (d < near.x) near = vec3(d, near.x, fract(h * 7.7));
		else if (d < near.y) near.y = d;
	}
	return near;
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	facing = normalize(mat3(MODEL_MATRIX) * (NORMAL / (scale * scale)));
	body = VERTEX * scale;
	span = scale * 0.5;
	cut = NORMAL;
	piece = hash(floor(MODEL_MATRIX[3].xyz * 37.0) * 0.13);
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 skin = texture(surface, place.zy * 1.3).rgb * w.x + texture(surface, place.xz * 1.3).rgb * w.y + texture(surface, place.xy * 1.3).rgb * w.z;
	skin = mix(vec3(dot(skin, vec3(0.3, 0.6, 0.1))), skin, 0.45);
	float away = length(VERTEX);
	float close = 1.0 - smoothstep(4.0, 11.0, away);
	float broad = noise(place * 1.7);
	float grit = noise(place * 31.0);
	float cast_face = smoothstep(0.80, 0.93, abs(cut.y));
	// Where the skin has flaked off a cast face, the inside shows too.
	float flake = smoothstep(0.60, 0.64, noise(body * 3.1 + piece * 40.0) + (grit - 0.5) * 0.12);
	float raw = max(1.0 - cast_face, flake * 0.85);
	vec3 col = skin * tint * 2.2 * mix(0.86, 1.08, broad) * mix(0.90, 1.06, grit) * mix(0.82, 1.08, piece);
	float height = grit * 0.0012;
	// Broken sides are pitted, with hollows darker than the ridges.
	col *= mix(1.0, mix(0.70, 1.16, noise(body * 13.0)), raw);
	float gloss = 0.0;
	if (close > 0.0) {
		// Bent space: crushed stone, not marbles.
		vec3 bent = vec3(noise(body * 47.0), noise(body * 47.0 + 19.0), noise(body * 47.0 + 41.0)) - 0.5;
		vec3 g = gravel(body * 30.0 + bent * 1.1 + piece * 90.0);
		float stone = smoothstep(0.16 + g.z * 0.40, 0.10 + g.z * 0.34, g.x) * step(0.30, fract(g.z * 13.0)) * raw * close;
		vec3 pebble = mix(vec3(0.30, 0.28, 0.26), vec3(0.60, 0.57, 0.52), fract(g.z * 3.0)) * tint * 1.7 * mix(vec3(1.0), vec3(1.12, 0.96, 0.82), fract(g.z * 5.0));
		col = mix(col, pebble * mix(0.8, 1.15, grit), stone * 0.55);
		height += stone * 0.004 + raw * noise(body * 13.0) * 0.012 - flake * cast_face * 0.004;
		// Air bubbles left by the formwork.
		vec3 bubble = gravel(body * 11.0 + 31.0);
		float pore = (1.0 - smoothstep(0.05, 0.10 + bubble.z * 0.06, bubble.x)) * cast_face * (1.0 - flake) * close;
		col *= 1.0 - pore * 0.65;
		height -= pore * 0.004;
	}
	float seam = noise(body * 2.3 + piece * 17.0) + (noise(body * 9.0) - 0.5) * 0.16;
	float crack = 1.0 - smoothstep(0.003, 0.003 + max(0.0045, fwidth(seam)), abs(seam - 0.5));
	col *= 1.0 - crack * 0.62 * mix(0.35, 1.0, cast_face);
	height -= crack * 0.004;
	// One plate in four keeps part of its floor finish.
	if (piece > 0.74 && cut.y > 0.9) {
		vec2 tile = body.xz / 0.30;
		vec2 line = abs(fract(tile) - 0.5);
		float wide = max(fwidth(tile.x), fwidth(tile.y));
		float joint = smoothstep(0.485 - wide, 0.495, max(line.x, line.y));
		float kept = step(0.42, hash(vec3(floor(tile), piece * 50.0))) * (1.0 - flake);
		vec3 glaze = mix(vec3(0.42, 0.50, 0.49), vec3(0.66, 0.62, 0.54), step(0.87, piece));
		col = mix(col, mix(glaze * mix(0.86, 1.04, broad), vec3(0.17, 0.16, 0.15), joint), kept);
		height += kept * (0.006 - joint * 0.004);
		gloss = kept * (1.0 - joint);
	}
	// Chipped arrises: paler, freshly broken.
	vec3 rim = span - abs(body);
	float arris = min(max(rim.x, rim.y), min(max(rim.y, rim.z), max(rim.x, rim.z)));
	float chip = 1.0 - smoothstep(0.004, 0.045, arris + (grit - 0.45) * 0.05);
	col = mix(col, col * 1.35 + 0.05, chip * 0.55);
	float dust = smoothstep(0.35, 0.95, n.y + (broad - 0.5) * 0.7) * (1.0 - gloss * 0.55);
	col = mix(col, vec3(0.47, 0.45, 0.42) * mix(0.9, 1.05, grit), dust * 0.55);
	col *= mix(1.0, 0.34, smoothstep(0.1, -0.9, n.y));
	float damp = smoothstep(0.58, 0.80, noise(vec3(place.x * 2.6, place.y * 0.55, place.z * 2.6))) * (1.0 - dust);
	col *= mix(vec3(1.0), vec3(0.56, 0.52, 0.48), damp * 0.8);
	ALBEDO = col * COLOR.rgb;
	// Relief from the height itself, so every mark above catches the lamp.
	vec3 across = dFdx(VERTEX);
	vec3 down = dFdy(VERTEX);
	vec3 r1 = cross(down, NORMAL);
	vec3 r2 = cross(NORMAL, across);
	float area = dot(across, r1);
	vec3 slope = sign(area) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(max(abs(area), 1e-7) * NORMAL - slope * close * 1.4);
	ROUGHNESS = mix(mix(0.94, 0.58, damp), 0.38, gloss * (1.0 - dust));
	SPECULAR = 0.35;
}
