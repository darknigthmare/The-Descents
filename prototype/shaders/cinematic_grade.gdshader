shader_type canvas_item;
render_mode unshaded;
// Finishing pass of the staged sequences: lens, halation, grade, grain.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 frame = vec2(1600.0, 900.0);
uniform float clock = 0.0;
uniform float exposure = 1.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform vec3 shadows = vec3(0.0);
uniform vec3 lights = vec3(1.0);
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float shade : hint_range(0.0, 1.0) = 0.0;
uniform float grain = 0.035;

vec3 hash3(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// Beads on the front element. Each one bends the picture like a small lens.
vec2 beads(vec2 uv, float cells, float amount) {
	vec2 p = uv * vec2(frame.x / frame.y, 1.0) * cells;
	vec2 id = floor(p);
	vec3 h = hash3(id + cells);
	float life = fract(clock * (0.05 + 0.07 * h.x) + h.y);
	vec2 centre = vec2(0.5) + (h.yz - 0.5) * 0.5;
	centre.y += life * life * 0.22;
	vec2 d = (fract(p) - centre) * vec2(1.0, 0.86);
	float radius = 0.20 * h.z * step(1.0 - amount * 0.34, h.x) * (1.0 - smoothstep(0.65, 1.0, life));
	float inside = 1.0 - smoothstep(radius * 0.55, radius + 0.001, length(d));
	return -d * inside * 1.7 / cells;
}

vec3 bright(vec2 uv, float lod) {
	vec3 c = textureLod(screen, uv, lod).rgb;
	return c * smoothstep(0.58, 1.0, max(c.r, max(c.g, c.b)));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 q = uv - 0.5;
	if (wet > 0.0) {
		uv += beads(uv, 15.0, wet) + beads(uv + 0.37, 31.0, wet);
	}
	// Colour fringes only reach the corners.
	vec2 fringe = q * dot(q, q) * 0.0055;
	vec3 c;
	c.r = texture(screen, uv + fringe).r;
	c.g = texture(screen, uv).g;
	c.b = texture(screen, uv - fringe).b;

	vec3 halo = bright(uv, 3.0) * 0.40 + bright(uv, 4.5) * 0.34 + bright(uv, 6.0) * 0.30;
	vec3 streak = vec3(0.0);
	for (int i = 1; i <= 7; i++) {
		float x = float(i) * float(i) * 0.0052;
		streak += (bright(uv + vec2(x, 0.0), 3.6) + bright(uv - vec2(x, 0.0), 3.6)) / float(i + 1);
	}
	c += halo * vec3(1.0, 0.88, 0.76) * 0.42 + streak * vec3(0.30, 0.55, 0.85) * 0.075;

	c *= exposure;
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(luma), c, saturation);
	// Contrast pivots on the mid tones of the encoded picture; the toe never clips to black.
	c = 0.40 * pow(max(c, vec3(0.0)) / 0.40, vec3(contrast));
	c = c / (1.0 + max(c - 0.82, vec3(0.0)));
	luma = clamp(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.0, 1.0);
	c = c * mix(vec3(1.0), lights, smoothstep(0.25, 0.85, luma)) + shadows * (1.0 - smoothstep(0.0, 0.42, luma));

	float edge = dot(q * vec2(1.0, 0.82), q * vec2(1.0, 0.82));
	c *= 1.0 - 0.95 * smoothstep(0.06, 0.52, edge);
	vec3 speck = hash3(floor(uv * frame * 0.72) + floor(clock * 24.0) * vec2(17.0, 59.0)) - 0.5;
	c += (speck.x * 0.75 + speck * 0.25) * grain * (1.0 - 0.6 * luma);
	COLOR = vec4(mix(clamp(c, 0.0, 1.0), vec3(0.004, 0.008, 0.011), shade), 1.0);
}
